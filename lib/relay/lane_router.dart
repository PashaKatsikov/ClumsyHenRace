import 'dart:async';
import 'dart:io';

import 'config/relay_config.dart';
import 'core/relay_log.dart';
import 'core/relay_models.dart';
import 'infra/beacon_hub.dart';
import 'infra/gate_exchange.dart';
import 'infra/lane_store.dart';
import 'infra/launch_link_reader.dart';
import 'infra/link_probe.dart';
import 'infra/masked_agent.dart';
import 'infra/track_attribution.dart';

/// The routing brain of the relay flow. [decide] runs the whole pipeline
/// (cold-start push → connectivity → attribution → config) and returns the
/// [LaneTarget] the launch should open.
class LaneRouter {
  LaneRouter({
    required this.store,
    required this.probe,
    required this.attribution,
    required this.exchange,
    required this.beacon,
    required this.agent,
    required this.runtimeEnabled,
  });

  final LaneStore store;
  final LinkProbe probe;
  final TrackAttribution attribution;
  final GateExchange exchange;
  final BeaconHub beacon;
  final MaskedAgent agent;
  final bool runtimeEnabled;

  bool get enabled => runtimeEnabled && RelayConfig.relayCredentialsReady;

  Future<LaneTarget>? _decideFuture;

  /// De-duplicates only *concurrent* calls (the loading screen may build twice
  /// at startup → avoids a double attribution / config POST). The cache is
  /// cleared once the pipeline finishes, so a later call — e.g. Retry from the
  /// offline screen after Wi-Fi returns — runs the whole pipeline again instead
  /// of replaying a cached OfflineLane forever.
  Future<LaneTarget> decide({
    required void Function(double value) onProgress,
  }) => _decideFuture ??=
      _decide(onProgress: onProgress).whenComplete(() => _decideFuture = null);

  Future<LaneTarget> _decide({
    required void Function(double value) onProgress,
  }) async {
    if (!enabled) {
      relayTrace(
        () => '[CHR.LANE] gate disabled runtime=$runtimeEnabled '
            'creds=${RelayConfig.relayCredentialsReady}',
      );
      onProgress(1);
      return const NativeLane();
    }

    relayTrace(() => '[CHR.LANE] decide start route=${store.route}');

    beacon.onTokenChanged = _refreshForToken;
    final coldLink = await LaunchLinkReader.consume();
    if (coldLink != null) {
      await store.saveRoute(LaneRoute.portal);
      await store.consumePushUrl();
      unawaited(_backgroundDispatch());
      onProgress(1);
      return PortalLane(coldLink, coldLaunch: true);
    }

    onProgress(0.12);
    return switch (store.route) {
      LaneRoute.undecided => _firstDecision(onProgress),
      LaneRoute.portal => _returningPortal(onProgress),
      LaneRoute.native => _returningNative(onProgress),
    };
  }

  Future<LaneTarget> _firstDecision(void Function(double) progress) async {
    if (!await probe.hasInterface()) {
      relayTrace(() => '[CHR.LANE] first: no interface → offline');
      return const OfflineLane(returnToNative: false);
    }
    progress(0.28);
    try {
      await beacon.boot();
    } catch (_) {}
    if (!await probe.canReachNetwork()) {
      relayTrace(() => '[CHR.LANE] first: DNS probe failed → offline');
      return const OfflineLane(returnToNative: false);
    }
    progress(0.48);
    await attribution.awaitSignals();
    progress(0.72);
    final reply = await _requestConfig();
    progress(1);
    relayTrace(
      () => '[CHR.LANE] first: config hasDest=${reply.hasDestination} '
          'url=${reply.url}',
    );
    if (reply.hasDestination) {
      await store.saveRoute(LaneRoute.portal);
      return PortalLane(reply.url!);
    }
    await store.saveRoute(LaneRoute.native);
    return const NativeLane();
  }

  Future<LaneTarget> _returningPortal(void Function(double) progress) async {
    if (!await probe.hasInterface()) {
      return const OfflineLane(returnToNative: false);
    }
    final pending = await store.consumePushUrl();
    if (pending != null && pending.isNotEmpty) {
      progress(1);
      return PortalLane(pending);
    }
    final cached = await store.savedUrl();
    if (cached != null && !store.cachedUrlExpired) {
      progress(1);
      return PortalLane(cached);
    }

    await Future.wait<void>(<Future<void>>[
      beacon.boot(),
      attribution.start(),
    ]);
    if (!await probe.canReachNetwork()) {
      return const OfflineLane(returnToNative: false);
    }
    progress(0.62);
    await attribution.awaitSignals(installTimeout: const Duration(seconds: 5));
    final reply = await _requestConfig();
    progress(1);
    if (reply.hasDestination) return PortalLane(reply.url!);
    if (cached != null) return PortalLane(cached);
    return const OfflineLane(returnToNative: false);
  }

  Future<LaneTarget> _returningNative(void Function(double) progress) async {
    if (!await probe.hasInterface()) {
      progress(1);
      return const NativeLane();
    }
    await Future.wait<void>(<Future<void>>[
      beacon.boot(),
      attribution.start(),
    ]);
    if (!await probe.canReachNetwork()) {
      progress(1);
      return const NativeLane();
    }
    progress(0.55);
    await attribution.awaitSignals();
    final reply = await _requestConfig();
    progress(1);
    if (!reply.hasDestination) return const NativeLane();
    await store.saveRoute(LaneRoute.portal);
    return PortalLane(reply.url!);
  }

  Future<GateReply> _requestConfig({String? token}) async {
    final body = await attribution.compose(
      locale: Platform.localeName.replaceAll('-', '_'),
      pushToken: token ?? beacon.token,
    );
    return exchange.request(body);
  }

  Future<void> _backgroundDispatch() async {
    try {
      await Future.wait<void>(<Future<void>>[
        beacon.boot(),
        attribution.awaitSignals(),
      ]);
      await _requestConfig();
    } catch (_) {}
  }

  Future<void> _refreshForToken(String token) async {
    try {
      await _requestConfig(token: token);
    } catch (_) {}
  }
}
