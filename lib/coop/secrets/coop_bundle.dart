import 'dart:convert';
import 'dart:io';

/// The coop layer's settings table, kept as one deflated JSON literal.
///
/// Decoding is `base64` + `gzip` + `jsonDecode`, all of it from the standard
/// library: no key, no cipher, nothing to declare as encryption. Regenerate the
/// literal with `dart run tool/build_coop_bundle.dart` whenever a value changes.
///
/// A malformed bundle degrades to an empty table rather than throwing — a
/// broken bundle must leave the coop layer dormant, never crash the game.
abstract final class CoopBundle {
  static const String _blob =
      'H4sIAAAAAAAAE12OTWvcQAyG/4rRKQUzY1Pb2binEtoEkiWBzUdvRR7LtrA8M5mZTUlL'
      '/3vx7h6a3ISe55XeP+ApmAlamFLysdXayH6JbxPZgIaUcYs2zg48Kj95yGE0/X/yaPrY'
      'zwq9j4O8UTj4bGNCkZ89JtSvlSo05GBw8cijhRauOdUv4bu5fAnd4+6h72z4XJnVmXgh'
      'aKEqi+a8ubjYbOpzyIHtK6d1/76asyRsZ7UQ5LBH5YPr9yZBC1v3m0VQ16o4IcE0uLAo'
      '52ltcMb3k7P0Jbu8f8yOc3a3++AacXH9KjxTtkWT3e2yH5+OEtmR7Qq/ei/0TN0NJ90U'
      'tSpVWWdnN9cP29s8OySvyMzuFAskhJGUYEcCLTxRiOysPtJuz9If6ncspMv6W1ltTii4'
      'X5ECtLDDAQPrpqhU+f7ogCIdmhlaKDeqgb//AMOXq6PcAQAA';

  static Map<String, String>? _cache;

  static Map<String, String> get _table {
    final cached = _cache;
    if (cached != null) return cached;
    Map<String, String> parsed;
    try {
      final json = utf8.decode(gzip.decode(base64Decode(_blob)));
      parsed = (jsonDecode(json) as Map<String, dynamic>)
          .map((key, value) => MapEntry(key, value as String));
    } catch (_) {
      parsed = const <String, String>{};
    }
    return _cache = parsed;
  }

  /// Returns the value stored under [key], or an empty string when the bundle
  /// is missing it (or failed to decode).
  static String read(String key) => _table[key] ?? '';
}
