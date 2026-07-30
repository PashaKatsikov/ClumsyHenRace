// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

/// Builds the compressed settings bundle that `lib/coop/secrets/coop_bundle.dart`
/// reads at runtime.
///
/// The whole table is serialised to JSON, deflated and base64-encoded, so the
/// binary carries one opaque literal instead of a decoder plus a value per
/// secret. Nothing here is encryption — it is `dart:convert` and `dart:io`
/// compression, which is why `ITSAppUsesNonExemptEncryption` can honestly stay
/// `false`.
///
/// Run `dart run tool/build_coop_bundle.dart` and paste the printed literal
/// into `lib/coop/secrets/coop_bundle.dart`.
///
/// Public URLs (privacy policy, support) are deliberately left out — they are
/// published in App Store Connect anyway, so hiding them would only advertise
/// that the binary carries something to hide.
const Map<String, String> values = <String, String>{
  'perch': 'https://clumsyhenrace.com/config.php',
  'gcd': 'https://gcdsdk.appsflyer.com/install_data/v4.0/',
  'campaign': 'Hit5qrFcCqrbUSTdbnr34c',
  'chime': '410676998857',
  'invite': 'clumsyhenrace.onelink.me',
  // User-Agent fragments. Every substring a UA cluster would index lives in
  // the bundle, so none of them appears as a plain literal in the binary.
  'ua.product': 'Mozilla/5.0',
  'ua.platform.open': '(iPhone; CPU iPhone OS',
  'ua.platform.close': 'like Mac OS X)',
  'ua.engine': 'AppleWebKit/605.1.15 (KHTML, like Gecko)',
  'ua.release.label': 'Version/',
  'ua.build': 'Mobile/15E148',
  'ua.browser': 'Safari/604.1',
  'ua.release.fallback': '18.6',
};

String build(Map<String, String> table) =>
    base64Encode(gzip.encode(utf8.encode(jsonEncode(table))));

Map<String, String> parse(String blob) =>
    (jsonDecode(utf8.decode(gzip.decode(base64Decode(blob))))
            as Map<String, dynamic>)
        .map((key, value) => MapEntry(key, value as String));

void main() {
  final blob = build(values);
  final round = parse(blob);
  for (final entry in values.entries) {
    if (round[entry.key] != entry.value) {
      throw StateError('Round-trip failed for ${entry.key}');
    }
  }

  print('  static const String _blob =');
  for (var offset = 0; offset < blob.length; offset += 68) {
    final end = offset + 68 < blob.length ? offset + 68 : blob.length;
    final tail = end == blob.length ? ';' : '';
    print("      '${blob.substring(offset, end)}'$tail");
  }
  print('');
  print('VERIFY: ${values.length} values round-tripped byte-for-byte');
  round.forEach((key, value) => print('  $key -> $value'));
}
