import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'coop_settings.dart';
import 'model/whisper.dart';
import 'trail_planner.dart';
import 'wire/campaign_watch.dart';
import 'wire/chime_center.dart';
import 'wire/coop_vault.dart';
import 'wire/perch_client.dart';
import 'wire/reach_sensor.dart';
import 'wire/roost_identity.dart';

/// Assembles the coop layer once at startup and hands back the planner the
/// splash screen drives.
///
/// Nothing here throws: if the settings are incomplete or Firebase refuses to
/// start, the planner comes back dormant and the app is simply the game.
class CoopRuntime {
  const CoopRuntime._(this.planner);

  final TrailPlanner planner;

  static Future<CoopRuntime> ignite() async {
    final vault = CoopVault();
    final identity = RoostIdentity();
    await Future.wait<void>(<Future<void>>[vault.open(), identity.warmUp()]);

    whisper(
      () => 'coop:boot ready=${CoopSettings.ready} '
          'perch=${CoopSettings.perchEndpoint} '
          'campaignKeyLen=${CoopSettings.campaignKey.length} '
          'project=${CoopSettings.chimeProject}',
    );

    final pushReady = CoopSettings.ready ? await _startFirebase() : false;

    return CoopRuntime._(
      TrailPlanner(
        vault: vault,
        identity: identity,
        sensor: ReachSensor(),
        campaign: CampaignWatch(identity),
        perch: PerchClient(identity, vault),
        // Attribution and the perch round-trip must run even when Firebase is
        // unavailable; only notifications depend on it.
        chime: ChimeCenter(vault, active: pushReady),
        settingsArmed: CoopSettings.ready,
      ),
    );
  }

  static Future<bool> _startFirebase() async {
    try {
      await Firebase.initializeApp();
    } catch (error) {
      whisper(() => 'coop:boot firebase unavailable $error');
      return false;
    }
    try {
      await FirebaseAppCheck.instance.activate(
        providerApple: kDebugMode
            ? const AppleDebugProvider()
            : const AppleAppAttestWithDeviceCheckFallbackProvider(),
      );
    } catch (error) {
      // App Check is an attestation nicety — it must never gate messaging.
      whisper(() => 'coop:boot app check skipped $error');
    }
    return true;
  }
}
