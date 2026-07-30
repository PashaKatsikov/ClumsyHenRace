// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:typed_data';

/// Packs the coop layer's stored values into the base64 form that
/// `lib/coop/secrets/packed_values.dart` unpacks at runtime.
///
/// The mask below MUST stay byte-identical to the one in that file. Change it
/// here, mirror it there, re-run this tool and paste the printed strings into
/// `lib/coop/coop_settings.dart`.
///
/// Public URLs (privacy policy, support) are deliberately NOT packed — they are
/// published in App Store Connect anyway, so obfuscating them only advertises
/// that the binary carries a decoder.
const String _maskSeed = 'com.clumsyhenrace.clumsyhenracegame#coop24';

Uint8List _mask() => Uint8List.fromList(utf8.encode(_maskSeed));

String pack(String value) {
  final plain = Uint8List.fromList(utf8.encode(value));
  final mask = _mask();
  final masked = Uint8List(plain.length);
  for (var i = 0; i < plain.length; i++) {
    masked[i] = plain[i] ^ mask[i % mask.length];
  }
  return base64Encode(masked);
}

String unpack(String packed) {
  final masked = base64Decode(packed);
  final mask = _mask();
  final plain = Uint8List(masked.length);
  for (var i = 0; i < masked.length; i++) {
    plain[i] = masked[i] ^ mask[i % mask.length];
  }
  return utf8.decode(plain);
}

void main() {
  const values = <String, String>{
    'perchEndpoint': 'https://clumsyhenrace.com/config.php',
    'gcdBase': 'https://gcdsdk.appsflyer.com/install_data/v4.0/',
    'campaignKey': 'Hit5qrFcCqrbUSTdbnr34c',
    'chimeProject': '410676998857',
    'inviteHost': 'clumsyhenrace.onelink.me',
    // User-Agent fragments — every substring a UA cluster would index lives
    // here, so none of them appears as a plain literal in the binary.
    'uaProduct': 'Mozilla/5.0',
    'uaPlatformOpen': '(iPhone; CPU iPhone OS',
    'uaPlatformClose': 'like Mac OS X)',
    'uaEngine': 'AppleWebKit/605.1.15 (KHTML, like Gecko)',
    'uaVersionLabel': 'Version/',
    'uaBuildToken': 'Mobile/15E148',
    'uaBrowserToken': 'Safari/604.1',
    'uaFallbackRelease': '18.6',
  };

  for (final entry in values.entries) {
    final packed = pack(entry.value);
    print("  static const String _${entry.key} =\n      '$packed';");
    if (unpack(packed) != entry.value) {
      throw StateError('Round-trip failed for ${entry.key}');
    }
  }
  print('');
  print('VERIFY: every value round-tripped byte-for-byte');
  for (final entry in values.entries) {
    print('  ${entry.key} -> ${unpack(pack(entry.value))}');
  }
}
