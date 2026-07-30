import 'secrets/packed_values.dart';

/// Configuration for the coop layer.
///
/// Packed values are produced by `dart run tool/pack_coop_values.dart` and
/// opened at runtime with [openPacked]. Public URLs stay plain on purpose:
/// they are already published in App Store Connect, so masking them would only
/// advertise that the binary carries a decoder.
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
  static const Duration organicRecheck = Duration(seconds: 9);

  /// Longest a cached destination may be reused, regardless of what expiry the
  /// server sent. Keeps a stale URL from living in secure storage forever.
  static const Duration cachedDestinationMaxAge = Duration(days: 6);

  static const Duration perchTimeout = Duration(seconds: 19);
  static const Duration gcdTimeout = Duration(seconds: 14);
  static const Duration signalsTimeout = Duration(seconds: 11);
  static const Duration returningSignalsTimeout = Duration(milliseconds: 6400);
  static const Duration deepLinkTimeout = Duration(milliseconds: 4200);

  // ── Packed values ─────────────────────────────────────────────────────────
  static const String _perchEndpoint =
      'CxsZXhBWWkIQFR0IHQsJBgtcAg8QQxAWBUoNHQ8FDABPHQ1T';
  static const String _gcdBase =
      'CxsZXhBWWkIUGgwWChlPAhVeEAoZFBYLRgYBH04KCxQVDAlPPAsOBFMbFVtDHkw=';
  static const String _campaignKey =
      'KwYZGxIeMw4wCBoHOyE1BwdAEV9BDg==';
  static const String _chimeProject =
      'V15dGFRaTFRLQV1S';
  static const String _inviteHost =
      'AAMYQxAVHQgdCwkGC1wODQBCCgIeQx4c';
  static const String _uaProduct =
      'LgAXRw8AFEJGV1g=';
  static const String _uaPlatformOpen =
      'SwY9RgwCEFZTOjgwThsxCwpABkw6Pg==';
  static const String _uaPlatformClose =
      'DwYGS0MhFA5TNjtFNls=';
  static const String _uaEngine =
      'Ih8dQgY7EA84EBxKWEJUTVQAUllVRTgxPCgiXkEPDAwETSJGAAQAWQ==';
  static const String _uaVersionLabel =
      'NQofXQoDG0I=';
  static const String _uaBuildToken =
      'LgAPRw8JWlxGPFlRVg==';
  static const String _uaBrowserToken =
      'MA4LTxEFWltDTUZU';
  static const String _uaFallbackRelease =
      'UldDGA==';

  static String get perchEndpoint => openPacked(_perchEndpoint);
  static String get gcdBase => openPacked(_gcdBase);
  static String get campaignKey => openPacked(_campaignKey);
  static String get chimeProject => openPacked(_chimeProject);
  static String get inviteHost => openPacked(_inviteHost);

  static String get uaProduct => openPacked(_uaProduct);
  static String get uaPlatformOpen => openPacked(_uaPlatformOpen);
  static String get uaPlatformClose => openPacked(_uaPlatformClose);
  static String get uaEngine => openPacked(_uaEngine);
  static String get uaVersionLabel => openPacked(_uaVersionLabel);
  static String get uaBuildToken => openPacked(_uaBuildToken);
  static String get uaBrowserToken => openPacked(_uaBrowserToken);
  static String get uaFallbackRelease => openPacked(_uaFallbackRelease);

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
