import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

import '../coop_settings.dart';
import '../model/whisper.dart';
import 'coop_vault.dart';

@pragma('vm:entry-point')
Future<void> chimeBackgroundHandler(RemoteMessage _) async {}

/// Firebase Messaging / APNs owner: token warm-up, foreground presentation,
/// permission handling and pulling a destination out of a notification.
class ChimeCenter {
  ChimeCenter(this._vault, {required this.active});

  /// APNs hands the token over asynchronously after registration; polling is
  /// the only way to know it landed before asking FCM for its own token.
  static const int _apnsPollsAtLaunch = 5;
  static const int _apnsPollsAfterGrant = 9;
  static const Duration _apnsPollStep = Duration(milliseconds: 720);
  static const Duration _initialMessageBudget = Duration(milliseconds: 5300);

  /// Keys a notification may carry the destination under, in priority order.
  static const List<String> _destinationKeys = <String>[
    'deep_link',
    'target',
    'url',
    'deeplink',
    'link',
  ];
  static const List<String> _nestedKeys = <String>['payload', 'data'];

  final CoopVault _vault;
  final bool active;

  FirebaseMessaging? _fcm;
  Future<void>? _startFuture;
  Future<bool>? _requestFuture;
  String? _token;

  /// Called when a notification is tapped while the shell is on screen.
  void Function(String destination)? onDestination;

  /// Called when APNs/FCM rotates the token, so the payload can be re-posted.
  void Function(String token)? onToken;

  String? get token => _token;

  Future<void> start() => _startFuture ??= _start();

  Future<void> _start() async {
    if (!active) return;
    final fcm = FirebaseMessaging.instance;
    _fcm = fcm;

    // A notification that launched the app cold is available exactly once —
    // stash it before anything else can consume the launch.
    final launchMessage = await fcm.getInitialMessage().timeout(
      _initialMessageBudget,
      onTimeout: () => null,
    );
    final launchDestination =
        launchMessage == null ? null : _findDestination(launchMessage.data);
    if (launchDestination != null) {
      await _vault.queueDestination(launchDestination);
    }

    FirebaseMessaging.onBackgroundMessage(chimeBackgroundHandler);
    await fcm.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    fcm.onTokenRefresh.listen((refreshed) {
      _token = refreshed;
      onToken?.call(refreshed);
    });

    FirebaseMessaging.onMessageOpenedApp.listen((message) {
      final destination = _findDestination(message.data);
      if (destination == null) return;
      final handler = onDestination;
      if (handler != null) {
        handler(destination);
      } else {
        // No shell mounted yet — hand it to the vault so the next launch picks
        // it up instead of dropping the tap.
        _vault.queueDestination(destination);
      }
    });

    await _awaitApns(_apnsPollsAtLaunch);
    _token = await fcm.getToken();
    whisper(() => 'coop:chime token ready=${_token?.isNotEmpty ?? false}');
  }

  String? _findDestination(Map<String, dynamic> data) {
    for (final key in _destinationKeys) {
      final value = data[key];
      if (value is! String) continue;
      final trimmed = value.trim();
      if (CoopSettings.acceptsDestination(trimmed)) return trimmed;
    }
    for (final key in _nestedKeys) {
      final nested = data[key];
      if (nested is! Map) continue;
      final found = _findDestination(Map<String, dynamic>.from(nested));
      if (found != null) return found;
    }
    return null;
  }

  Future<void> _awaitApns(int polls) async {
    final fcm = _fcm;
    if (fcm == null) return;
    for (var attempt = 0; attempt < polls; attempt++) {
      try {
        final apns = await fcm.getAPNSToken();
        if (apns != null && apns.isNotEmpty) return;
      } catch (_) {}
      await Future<void>.delayed(_apnsPollStep);
    }
  }

  /// Whether it makes sense to show the in-app invite before the OS prompt.
  Future<bool> canInvite() async {
    if (!active || _vault.chimeBlockedByOs) return false;
    final fcm = _fcm;
    if (fcm == null) return false;
    final state = (await fcm.getNotificationSettings()).authorizationStatus;
    if (state == AuthorizationStatus.denied) {
      await _vault.markChimeBlockedByOs();
      return false;
    }
    return state == AuthorizationStatus.notDetermined ||
        state == AuthorizationStatus.provisional;
  }

  Future<bool> requestPermission() => _requestFuture ??= _requestPermission()
      .whenComplete(() => _requestFuture = null);

  Future<bool> _requestPermission() async {
    final fcm = _fcm;
    if (!active || fcm == null) return false;

    final outcome = await fcm.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );
    final granted =
        outcome.authorizationStatus == AuthorizationStatus.authorized ||
            outcome.authorizationStatus == AuthorizationStatus.provisional;

    await _vault.setChimeGranted(granted);
    if (!granted) {
      if (outcome.authorizationStatus == AuthorizationStatus.denied) {
        await _vault.markChimeBlockedByOs();
      }
      return false;
    }

    await _awaitApns(_apnsPollsAfterGrant);
    _token = await fcm.getToken();
    final fresh = _token;
    if (fresh != null && fresh.isNotEmpty) onToken?.call(fresh);
    return true;
  }
}
