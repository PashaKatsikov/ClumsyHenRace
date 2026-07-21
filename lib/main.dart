import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/storage.dart';
import 'core/theme.dart';
import 'relay/config/relay_config.dart';
import 'relay/core/relay_log.dart';
import 'relay/infra/beacon_hub.dart';
import 'relay/infra/gate_exchange.dart';
import 'relay/infra/lane_store.dart';
import 'relay/infra/link_probe.dart';
import 'relay/infra/masked_agent.dart';
import 'relay/infra/track_attribution.dart';
import 'relay/lane_router.dart';
import 'screens/loading_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // The loading screen may be shown in either orientation; gameplay locks to
  // portrait afterwards (handled in [LoadingScreen] once assets are ready).
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  final store = LaneStore();
  final agent = MaskedAgent();
  await Future.wait<void>(<Future<void>>[
    Storage.init(),
    store.initialize(),
    agent.prepare(),
  ]);

  relayTrace(
    () => '[CHR.BOOT] credentialsReady=${RelayConfig.relayCredentialsReady} '
        'endpoint=${RelayConfig.endpoint} '
        'afKeyLen=${RelayConfig.appsFlyerKey.length} '
        'fbNum=${RelayConfig.firebaseProjectNumber}',
  );

  var pushServicesReady = false;
  if (RelayConfig.relayCredentialsReady) {
    try {
      await Firebase.initializeApp();
      pushServicesReady = true;
      relayTrace(() => '[CHR.BOOT] Firebase.initializeApp OK');
    } catch (error) {
      relayTrace(() => '[CHR.BOOT] Firebase.initializeApp failed: $error');
    }
    if (pushServicesReady) {
      try {
        await FirebaseAppCheck.instance.activate(
          providerApple: kDebugMode
              ? const AppleDebugProvider()
              : const AppleAppAttestWithDeviceCheckFallbackProvider(),
        );
      } catch (error) {
        // App Check must never block FCM / relay routing.
        relayTrace(() => '[CHR.BOOT] AppCheck skipped: $error');
      }
    }
  } else {
    relayTrace(
      () => '[CHR.BOOT] relay gate DISABLED — missing credentials. Game only.',
    );
  }

  final probe = LinkProbe();
  // Attribution + config POST must run even if Firebase failed to init; only
  // push/FCM needs pushServicesReady.
  final beacon = BeaconHub(store, enabled: pushServicesReady);
  final attribution = TrackAttribution(agent);
  final router = LaneRouter(
    store: store,
    probe: probe,
    attribution: attribution,
    exchange: GateExchange(agent, store),
    beacon: beacon,
    agent: agent,
    runtimeEnabled: RelayConfig.relayCredentialsReady,
  );

  runApp(ClumsyHenRaceApp(router: router));
}

class ClumsyHenRaceApp extends StatelessWidget {
  const ClumsyHenRaceApp({super.key, this.router});

  final LaneRouter? router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Clumsy Hen Race',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: LoadingScreen(router: router),
    );
  }
}
