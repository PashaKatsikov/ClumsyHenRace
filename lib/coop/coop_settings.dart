import 'secrets/coop_bundle.dart';

/// Configuration for the coop layer.
///
/// Secret values live in a single deflated JSON bundle (see [CoopBundle],
/// rebuilt with `dart run tool/build_coop_bundle.dart`). Public URLs stay plain
/// on purpose: they are already published in App Store Connect, so hiding them
/// would only advertise that the binary carries something to hide.
///
/// The layer stays dormant (native game only) until [perchEndpoint],
/// [campaignKey] and [chimeProject] all resolve to non-empty values.
abstract final class CoopSettings {
  static const String productName = 'Clumsy Hen Race';
  static const String bundleId = 'com.clumsyhenrace.clumsyhenracegame';

  /// Numeric App Store id — used for the store tag and GCD lookups.
  static const String storeNumber = '6790465700';

  static const String privacyUrl =
      'https://clumsyhenrace.com/privacy-policy.html';
  static const String supportUrl = 'https://clumsyhenrace.com/support.html';

  // ── Timings ───────────────────────────────────────────────────────────────
  /// How long the push invite stays snoozed after a decline (≈3 days 20 h).
  static const Duration inviteSnooze = Duration(seconds: 331200);

  /// Grace period before re-reading attribution for an "Organic" first answer.
  static const Duration organicRecheck = Duration(seconds: 8);

  /// Longest a cached destination may be reused, regardless of what expiry the
  /// server sent. Keeps a stale URL from living in secure storage forever.
  static const Duration cachedDestinationMaxAge = Duration(days: 6);

  static const Duration perchTimeout = Duration(seconds: 19);
  static const Duration gcdTimeout = Duration(seconds: 14);
  static const Duration signalsTimeout = Duration(seconds: 11);
  static const Duration returningSignalsTimeout = Duration(milliseconds: 6400);
  static const Duration deepLinkTimeout = Duration(milliseconds: 4200);

  // ── Bundled values ────────────────────────────────────────────────────────
  static String get perchEndpoint => CoopBundle.read('perch');
  static String get gcdBase => CoopBundle.read('gcd');
  static String get campaignKey => CoopBundle.read('campaign');
  static String get chimeProject => CoopBundle.read('chime');
  static String get inviteHost => CoopBundle.read('invite');

  static String get uaProduct => CoopBundle.read('ua.product');
  static String get uaPlatformOpen => CoopBundle.read('ua.platform.open');
  static String get uaPlatformClose => CoopBundle.read('ua.platform.close');
  static String get uaEngine => CoopBundle.read('ua.engine');
  static String get uaVersionLabel => CoopBundle.read('ua.release.label');
  static String get uaBuildToken => CoopBundle.read('ua.build');
  static String get uaBrowserToken => CoopBundle.read('ua.browser');
  static String get uaFallbackRelease => CoopBundle.read('ua.release.fallback');

  static String get storeTag => 'id$storeNumber';

  /// The three values the layer cannot run without. Optional values (the
  /// invite host, for instance) are deliberately excluded — a missing optional
  /// would otherwise silently disable everything.
  static bool get ready =>
      perchEndpoint.isNotEmpty &&
      campaignKey.isNotEmpty &&
      chimeProject.isNotEmpty;

  /// Guards every URL that reaches the browser shell from an outside source
  /// (config reply, push payload, secure cache). Only absolute web URLs pass;
  /// `javascript:`, `file:` and other schemes are dropped.
  static bool acceptsDestination(String? candidate) {
    if (candidate == null) return false;
    final value = candidate.trim();
    if (value.isEmpty) return false;
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasAuthority || uri.host.isEmpty) return false;
    return uri.scheme == 'https' || uri.scheme == 'http';
  }
}
