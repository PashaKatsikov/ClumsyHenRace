import '../coop_settings.dart';

/// Which trail an install has been committed to.
///
/// [unset] means the backend has not answered yet for this install; it is the
/// only state that may still turn into either of the other two.
enum CoopTrail {
  nest,
  outer,
  unset;

  /// Persisted form. The legacy spellings are still accepted by [read] so an
  /// app updated from an older build keeps the trail it was already on.
  String get stored => switch (this) {
    CoopTrail.nest => 'nest',
    CoopTrail.outer => 'outer',
    CoopTrail.unset => 'unset',
  };

  static CoopTrail read(String? raw) => switch (raw) {
    'outer' || 'portal' || 'web' => CoopTrail.outer,
    'nest' || 'native' || 'game' => CoopTrail.nest,
    _ => CoopTrail.unset,
  };
}

/// Parsed answer from the perch (config) endpoint.
///
/// The wire contract is fixed by the backend — `ok`, `url`, `expires` and
/// `message` are forwarded verbatim and must not be renamed.
class PerchReply {
  const PerchReply._({
    required this.accepted,
    this.destination,
    this.expiresAt,
    this.note,
  });

  factory PerchReply.fromWire(Map<String, dynamic> wire) {
    final rawExpiry = wire['expires'];
    final rawUrl = wire['url'];
    return PerchReply._(
      accepted: wire['ok'] == true,
      destination: rawUrl is String ? rawUrl : null,
      expiresAt: rawExpiry is num
          ? rawExpiry.toInt()
          : int.tryParse(rawExpiry?.toString() ?? ''),
      note: wire['message']?.toString(),
    );
  }

  factory PerchReply.declined(String note) =>
      PerchReply._(accepted: false, note: note);

  final bool accepted;
  final String? destination;
  final int? expiresAt;
  final String? note;

  /// True only when the backend granted a destination AND that destination is
  /// an absolute web URL we are willing to open.
  bool get grantsDestination =>
      accepted && CoopSettings.acceptsDestination(destination);
}

/// Where the planner decided this launch should land.
sealed class TrailStop {
  const TrailStop();
}

/// The native game — organic installs, reviewers, and every launch made while
/// the coop layer is dormant.
final class NestStop extends TrailStop {
  const NestStop();
}

/// The browser shell, on [destination].
final class OuterStop extends TrailStop {
  const OuterStop(this.destination, {this.fromColdTap = false});

  final String destination;

  /// Set when the launch came from tapping a notification while the app was
  /// not running — the shell needs a different viewport warm-up for that.
  final bool fromColdTap;
}

/// No usable connection on a launch that needs one. Installs already committed
/// to the game never reach this stop — the game plays fine offline.
final class AdriftStop extends TrailStop {
  const AdriftStop();
}
