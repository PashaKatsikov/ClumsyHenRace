import 'dart:async';
import 'dart:io';

import 'coop_settings.dart';
import 'model/trail.dart';
import 'model/whisper.dart';
import 'wire/campaign_watch.dart';
import 'wire/chime_center.dart';
import 'wire/cold_tap_slot.dart';
import 'wire/coop_vault.dart';
import 'wire/perch_client.dart';
import 'wire/reach_sensor.dart';
import 'wire/roost_identity.dart';

/// Reports how far the launch pipeline has come, so the splash bar can track
/// real work instead of a canned animation.
typedef ProgressReport = void Function(double fraction);

/// Decides where a launch lands.
///
/// [plan] runs the whole pipeline once: cold notification tap, connectivity,
/// attribution, then the perch round-trip.
class TrailPlanner {
  TrailPlanner({
    required this.vault,
    required this.sensor,
    required this.campaign,
    required this.perch,
    required this.chime,
    required this.identity,
    required this.settingsArmed,
  });

  final CoopVault vault;
  final ReachSensor sensor;
  final CampaignWatch campaign;
  final PerchClient perch;
  final ChimeCenter chime;
  final RoostIdentity identity;

  /// Whether the build was assembled with the layer switched on. The layer also
  /// needs its settings to resolve — see [armed].
  final bool settingsArmed;

  Future<TrailStop>? _inFlight;

  bool get armed => settingsArmed && CoopSettings.ready;

  /// De-duplicates *concurrent* calls only — the splash can build twice at
  /// startup and would otherwise fire two attribution runs and two perch posts.
  /// The handle is released when the pipeline ends, so a later call (Retry on
  /// the offline screen, say) runs the whole thing again instead of replaying
  /// a stale answer forever.
  Future<TrailStop> plan({required ProgressReport report}) =>
      _inFlight ??= _plan(report).whenComplete(() => _inFlight = null);

  Future<TrailStop> _plan(ProgressReport report) async {
    if (!armed) {
      whisper(
        () => 'coop:trail dormant build=$settingsArmed '
            'settings=${CoopSettings.ready}',
      );
      report(1);
      return const NestStop();
    }

    whisper(() => 'coop:trail planning from ${vault.trail.stored}');
    chime.onToken = _repostWithToken;

    // A cold notification tap outranks everything else. It must be consumed
    // before the network check and before attribution, or a slow pipeline
    // races it away and the tap lands on the wrong screen.
    final tapped = await ColdTapSlot.take();
    if (tapped != null) {
      await vault.commitTrail(CoopTrail.outer);
      await vault.takeQueuedDestination();
      unawaited(_catchUpInBackground());
      report(1);
      return OuterStop(tapped, fromColdTap: true);
    }

    report(0.1);
    return switch (vault.trail) {
      CoopTrail.unset => _decideFirstLaunch(report),
      CoopTrail.outer => _resumeOuter(report),
      CoopTrail.nest => _resumeNest(report),
    };
  }

  // ── First launch ──────────────────────────────────────────────────────────

  Future<TrailStop> _decideFirstLaunch(ProgressReport report) async {
    if (!await sensor.hasTransport()) {
      whisper(() => 'coop:trail first launch has no transport');
      return const AdriftStop();
    }

    report(0.3);
    await _startChimeQuietly();

    if (!await sensor.reachable()) {
      whisper(() => 'coop:trail first launch cannot reach the network');
      return const AdriftStop();
    }

    report(0.5);
    await campaign.settle();
    report(0.75);

    final reply = await _askPerch();
    report(1);
    whisper(
      () => 'coop:trail first answer granted=${reply.grantsDestination}',
    );

    // Only a real answer may commit the trail. Committing to the nest on a
    // network failure would trap an attributed install in the game forever.
    if (reply.grantsDestination) {
      await vault.commitTrail(CoopTrail.outer);
      return OuterStop(reply.destination!);
    }
    await vault.commitTrail(CoopTrail.nest);
    return const NestStop();
  }

  // ── Returning: already on the outer trail ─────────────────────────────────

  Future<TrailStop> _resumeOuter(ProgressReport report) async {
    if (!await sensor.hasTransport()) return const AdriftStop();

    // A queued notification destination wins over the remembered one.
    final queued = await vault.takeQueuedDestination();
    if (queued != null) {
      report(1);
      return OuterStop(queued);
    }

    final remembered = await vault.currentDestination();
    if (remembered != null && !vault.destinationStale) {
      report(1);
      return OuterStop(remembered);
    }

    await _warmSignals();
    if (!await sensor.reachable()) return const AdriftStop();

    report(0.66);
    await campaign.settle(
      conversionBudget: CoopSettings.returningSignalsTimeout,
    );

    final reply = await _askPerch();
    report(1);
    if (reply.grantsDestination) return OuterStop(reply.destination!);
    if (remembered != null) return OuterStop(remembered);
    return const AdriftStop();
  }

  // ── Returning: committed to the game ──────────────────────────────────────

  Future<TrailStop> _resumeNest(ProgressReport report) async {
    // The game works offline, so nothing here may ever route to the offline
    // screen — a failed re-check simply keeps the player in the game.
    if (!await sensor.hasTransport()) {
      report(1);
      return const NestStop();
    }

    await _warmSignals();
    if (!await sensor.reachable()) {
      report(1);
      return const NestStop();
    }

    report(0.58);
    await campaign.settle();

    final reply = await _askPerch();
    report(1);
    if (!reply.grantsDestination) return const NestStop();

    await vault.commitTrail(CoopTrail.outer);
    return OuterStop(reply.destination!);
  }

  // ── Shared steps ──────────────────────────────────────────────────────────

  /// Brings notifications and attribution up together. Neither may abort the
  /// launch: a planner that throws here would drop an attributed install into
  /// the game, which is exactly the outcome the pipeline exists to prevent.
  Future<void> _warmSignals() => Future.wait<void>(<Future<void>>[
    _startChimeQuietly(),
    campaign.launch(),
  ]);

  Future<void> _startChimeQuietly() async {
    try {
      await chime.start();
    } catch (error) {
      whisper(() => 'coop:trail chime unavailable $error');
    }
  }

  Future<PerchReply> _askPerch({String? token}) async {
    final payload = await campaign.buildPayload(
      locale: Platform.localeName.replaceAll('-', '_'),
      chimeToken: token ?? chime.token,
    );
    return perch.ask(payload);
  }

  /// After a cold tap we already know where to go, but the backend still wants
  /// the session reported. Runs detached so it never delays the shell.
  Future<void> _catchUpInBackground() async {
    try {
      await Future.wait<void>(<Future<void>>[
        chime.start(),
        campaign.settle(),
      ]);
      await _askPerch();
    } catch (_) {}
  }

  Future<void> _repostWithToken(String token) async {
    try {
      await _askPerch(token: token);
    } catch (_) {}
  }
}
