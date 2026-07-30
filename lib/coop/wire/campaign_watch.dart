import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:appsflyer_sdk/appsflyer_sdk.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../coop_settings.dart';
import '../model/whisper.dart';
import 'roost_identity.dart';

/// Owns everything attribution: the tracking prompt, the install conversion and
/// deep-link callbacks, the organic false-positive recheck, and the flat
/// payload the perch endpoint expects.
class CampaignWatch {
  CampaignWatch(this._identity);

  /// Delay between the first rendered frame and the tracking prompt. Asking
  /// while the splash is still settling produces a prompt over a blank screen.
  static const Duration _promptDelay = Duration(milliseconds: 540);

  /// Keys the SDK may hand back that are not attribution data.
  static const List<String> _payloadContainers = <String>['payload'];

  final RoostIdentity _identity;
  AppsflyerSdk? _sdk;

  Map<String, dynamic>? _conversion;
  Map<String, dynamic>? _reopen;
  Map<String, dynamic>? _deepLink;

  Future<void>? _launchFuture;
  final Completer<void> _conversionSettled = Completer<void>();
  final Completer<void> _deepLinkSettled = Completer<void>();

  Future<void> launch() => _launchFuture ??= _launch();

  Future<void> _launch() async {
    if (!CoopSettings.ready) {
      _settleAll();
      return;
    }
    try {
      await _promptForTracking();
      final sdk = AppsflyerSdk(
        AppsFlyerOptions(
          afDevKey: CoopSettings.campaignKey,
          appId: CoopSettings.storeNumber,
          showDebug: kDebugMode,
          timeToWaitForATTUserAuthorization: 4,
        ),
      );
      _sdk = sdk;
      sdk.onInstallConversionData(_absorbConversion);
      sdk.onAppOpenAttribution((raw) => _reopen = _unwrap(raw));
      sdk.onDeepLinking(_absorbDeepLink);
      await sdk.initSdk(
        registerConversionDataCallback: true,
        registerOnAppOpenAttributionCallback: true,
        registerOnDeepLinkingCallback: true,
      );
    } catch (error) {
      whisper(() => 'coop:signals ✕ start failed $error');
      _settleAll();
    }
  }

  Future<void> _promptForTracking() async {
    if (!Platform.isIOS) return;
    final current = await AppTrackingTransparency.trackingAuthorizationStatus;
    if (current != TrackingStatus.notDetermined) return;
    await WidgetsBinding.instance.endOfFrame;
    await Future<void>.delayed(_promptDelay);
    await AppTrackingTransparency.requestTrackingAuthorization();
  }

  void _absorbDeepLink(DeepLinkResult result) {
    final click = result.deepLink?.clickEvent;
    if (click != null) _deepLink = Map<String, dynamic>.from(click);
    if (!_deepLinkSettled.isCompleted) _deepLinkSettled.complete();
  }

  Future<void> _absorbConversion(dynamic raw) async {
    try {
      final data = _unwrap(raw);
      final state = data['status']?.toString().toLowerCase();

      // When AppsFlyer cannot reach its own servers (an ad-blocking VPN
      // blackholing *.appsflyersdk.com, for instance) it still calls back —
      // with an error map. Merging that into the payload would poison it.
      final unusable =
          state == 'failure' ||
              (data['af_status'] == null && data.containsKey('status'));

      whisper(
        () => 'coop:signals conversion state=$state '
            'af_status=${data['af_status']} fields=${data.keys.toList()}',
      );

      if (unusable) {
        _conversion = <String, dynamic>{};
      } else if (data['af_status'] == 'Organic') {
        // A first "Organic" answer is often a race, not the truth. Give the
        // network a moment, then ask the server-side lookup directly.
        await Future<void>.delayed(CoopSettings.organicRecheck);
        _conversion = await _lookupConversion() ?? data;
      } else {
        _conversion = data;
      }
    } catch (error) {
      whisper(() => 'coop:signals ✕ conversion parse $error');
      _conversion = <String, dynamic>{};
    } finally {
      if (!_conversionSettled.isCompleted) _conversionSettled.complete();
    }
  }

  Map<String, dynamic> _unwrap(dynamic raw) {
    if (raw is! Map) return <String, dynamic>{};
    final map = Map<String, dynamic>.from(raw);
    for (final container in _payloadContainers) {
      final nested = map[container];
      if (nested is Map) return Map<String, dynamic>.from(nested);
    }
    return map;
  }

  Future<Map<String, dynamic>?> _lookupConversion() async {
    final uid = await campaignId();
    if (uid == null || uid.isEmpty) return null;
    try {
      // The iOS lookup is keyed by the numeric App Store id, not the bundle id.
      final base = CoopSettings.gcdBase;
      final joiner = base.contains('?') ? '&' : '?';
      final endpoint = Uri.parse(
        '$base${joiner}app_id=${CoopSettings.storeNumber}&device_id=$uid',
      );
      final answer = await _identity.get(
        endpoint,
        headers: <String, String>{
          'Authorization': 'Bearer ${CoopSettings.campaignKey}',
        },
      ).timeout(CoopSettings.gcdTimeout);
      if (answer.statusCode != 200) return null;
      final decoded = jsonDecode(answer.body);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  /// Waits until both the conversion and the deep-link callbacks have either
  /// fired or timed out. Never throws — a timeout simply means the payload goes
  /// out with whatever arrived in time.
  Future<void> settle({Duration? conversionBudget}) async {
    await launch();
    await Future.wait<void>(<Future<void>>[
      _conversionSettled.future.timeout(
        conversionBudget ?? CoopSettings.signalsTimeout,
        onTimeout: () {},
      ),
      _deepLinkSettled.future.timeout(
        CoopSettings.deepLinkTimeout,
        onTimeout: () {},
      ),
    ]);
  }

  Future<String?> campaignId() async {
    try {
      return await _sdk?.getAppsFlyerUID();
    } catch (_) {
      return null;
    }
  }

  /// Builds the perch payload. Attribution fields are forwarded verbatim; only
  /// the documented device-side fields are added on top.
  Future<Map<String, dynamic>> buildPayload({
    required String locale,
    String? chimeToken,
  }) async {
    final payload = <String, dynamic>{...?_conversion};
    for (final extra in <Map<String, dynamic>?>[_reopen, _deepLink]) {
      extra?.forEach((key, value) => payload.putIfAbsent(key, () => value));
    }

    payload['af_id'] = await campaignId() ?? payload['af_id'] ?? '';
    payload['bundle_id'] = CoopSettings.bundleId;
    payload['os'] = 'iOS';
    payload['store_id'] = CoopSettings.storeTag;
    payload['locale'] = locale;

    // Omitted entirely when the token is not ready yet — never sent empty. The
    // token-refresh callback re-posts once APNs delivers it.
    if (chimeToken != null &&
        chimeToken.isNotEmpty &&
        CoopSettings.chimeProject.isNotEmpty) {
      payload['push_token'] = chimeToken;
      payload['firebase_project_id'] = CoopSettings.chimeProject;
    }

    final advertisingId = await _advertisingId();
    if (advertisingId != null) payload['sub_id_10'] = advertisingId;

    whisper(() => 'coop:signals payload ${jsonEncode(payload)}');
    return payload;
  }

  Future<String?> _advertisingId() async {
    if (!Platform.isIOS) return null;
    try {
      final status = await AppTrackingTransparency.trackingAuthorizationStatus;
      if (status != TrackingStatus.authorized) return null;
      final idfa = await AppTrackingTransparency.getAdvertisingIdentifier();
      if (idfa.isEmpty || idfa.startsWith('00000000-')) return null;
      return idfa;
    } catch (_) {
      return null;
    }
  }

  void _settleAll() {
    if (!_conversionSettled.isCompleted) _conversionSettled.complete();
    if (!_deepLinkSettled.isCompleted) _deepLinkSettled.complete();
  }
}
