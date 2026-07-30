import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../coop_settings.dart';
import '../model/trail.dart';

/// Persistence for the coop layer: the committed trail, the current and queued
/// destinations, push consent flags and the invite cooldown.
///
/// Plain flags live in [SharedPreferences]; anything that is a URL lives in the
/// keychain via [FlutterSecureStorage].
class CoopVault {
  static const String _kTrail = 'coop.trail';
  static const String _kTrailUntil = 'coop.trail.until';
  static const String _kStoredAt = 'coop.dest.stored.at';
  static const String _kInviteResume = 'coop.invite.resume';
  static const String _kChimeGranted = 'coop.chime.granted';
  static const String _kChimeBlocked = 'coop.chime.blocked';
  static const String _kCurrentDest = 'coop.dest.current';
  static const String _kQueuedDest = 'coop.dest.queued';

  /// Keys written by builds shipped before this layout. Carried over once on
  /// first launch after the update so an existing install keeps its trail
  /// instead of being treated as a brand-new one.
  static const Map<String, String> _inheritedFlags = <String, String>{
    'chr.lane.route': _kTrail,
    'chr.lane.expiry': _kTrailUntil,
    'chr.lane.invite.after': _kInviteResume,
    'chr.lane.push.allowed': _kChimeGranted,
    'chr.lane.push.os_denied': _kChimeBlocked,
  };
  static const Map<String, String> _inheritedSecrets = <String, String>{
    'chr.lane.secure.destination': _kCurrentDest,
    'chr.lane.secure.pending': _kQueuedDest,
  };

  final FlutterSecureStorage _keychain = const FlutterSecureStorage();
  late SharedPreferences _flags;

  Future<void> open() async {
    _flags = await SharedPreferences.getInstance();
    await _inherit();
  }

  Future<void> _inherit() async {
    final carriedSomething =
        _inheritedFlags.keys.any(_flags.containsKey);

    for (final entry in _inheritedFlags.entries) {
      if (!_flags.containsKey(entry.key)) continue;
      if (!_flags.containsKey(entry.value)) {
        final carried = _flags.get(entry.key);
        if (carried is String) await _flags.setString(entry.value, carried);
        if (carried is int) await _flags.setInt(entry.value, carried);
        if (carried is bool) await _flags.setBool(entry.value, carried);
      }
      await _flags.remove(entry.key);
    }
    for (final entry in _inheritedSecrets.entries) {
      try {
        final carried = await _keychain.read(key: entry.key);
        if (carried == null) continue;
        if (await _keychain.read(key: entry.value) == null) {
          await _keychain.write(key: entry.value, value: carried);
        }
        await _keychain.delete(key: entry.key);
      } catch (_) {
        // A keychain hiccup must never block startup.
      }
    }

    // Older builds did not record when a destination was cached. Treat the
    // upgrade as the moment it was stored, so a still-valid destination is not
    // discarded just because its age is unknown.
    if (carriedSomething && !_flags.containsKey(_kStoredAt)) {
      await _flags.setInt(
        _kStoredAt,
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
      );
    }
  }

  CoopTrail get trail => CoopTrail.read(_flags.getString(_kTrail));

  Future<void> commitTrail(CoopTrail value) =>
      _flags.setString(_kTrail, value.stored);

  // ── Destinations ──────────────────────────────────────────────────────────

  Future<String?> currentDestination() async {
    try {
      return await _keychain.read(key: _kCurrentDest);
    } catch (_) {
      return null;
    }
  }

  Future<void> rememberDestination(String url, int? expiresAtEpoch) async {
    try {
      await _keychain.write(key: _kCurrentDest, value: url);
      await _flags.setInt(
        _kStoredAt,
        DateTime.now().millisecondsSinceEpoch ~/ 1000,
      );
      if (expiresAtEpoch != null) {
        await _flags.setInt(_kTrailUntil, expiresAtEpoch);
      }
    } catch (_) {}
  }

  /// A remembered destination is reusable only while the server-provided
  /// expiry is in the future AND it is younger than
  /// [CoopSettings.cachedDestinationMaxAge].
  bool get destinationStale {
    final nowSeconds = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final until = _flags.getInt(_kTrailUntil);
    if (until == null || nowSeconds >= until) return true;
    final storedAt = _flags.getInt(_kStoredAt);
    if (storedAt == null) return true;
    final age = nowSeconds - storedAt;
    return age >= CoopSettings.cachedDestinationMaxAge.inSeconds;
  }

  Future<void> queueDestination(String url) async {
    final trimmed = url.trim();
    if (!CoopSettings.acceptsDestination(trimmed)) return;
    try {
      await _keychain.write(key: _kQueuedDest, value: trimmed);
    } catch (_) {}
  }

  /// Reads and clears the queued destination — it is one-shot by design.
  Future<String?> takeQueuedDestination() async {
    try {
      final queued = await _keychain.read(key: _kQueuedDest);
      if (queued == null) return null;
      await _keychain.delete(key: _kQueuedDest);
      return CoopSettings.acceptsDestination(queued) ? queued : null;
    } catch (_) {
      return null;
    }
  }

  // ── Push consent ──────────────────────────────────────────────────────────

  bool get chimeGranted => _flags.getBool(_kChimeGranted) ?? false;
  bool get chimeBlockedByOs => _flags.getBool(_kChimeBlocked) ?? false;

  Future<void> setChimeGranted(bool value) =>
      _flags.setBool(_kChimeGranted, value);

  Future<void> markChimeBlockedByOs() => _flags.setBool(_kChimeBlocked, true);

  bool get inviteDue {
    if (chimeGranted || chimeBlockedByOs) return false;
    final resumeAt = _flags.getInt(_kInviteResume);
    if (resumeAt == null) return true;
    return DateTime.now().millisecondsSinceEpoch ~/ 1000 >= resumeAt;
  }

  Future<void> snoozeInvite() {
    final resumeAt = DateTime.now().millisecondsSinceEpoch ~/ 1000 +
        CoopSettings.inviteSnooze.inSeconds;
    return _flags.setInt(_kInviteResume, resumeAt);
  }
}
