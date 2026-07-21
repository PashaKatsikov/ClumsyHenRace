// ignore_for_file: avoid_print

import 'dart:typed_data';

/// Keep this keystream byte-identical to lib/relay/core/veil_cipher.dart.
/// After changing the drift key here, mirror it there and re-run this tool,
/// then paste the printed arrays into lib/relay/config/relay_config.dart.
const List<int> _driftKey = <int>[
  0x63, 0x68, 0x72, 0x2E, 0x6C, 0x61, 0x6E, 0x65, 0x2E, 0x76, 0x33, 0x37, 0x21,
];

Uint8List _veilStream(int length) {
  var hash = 0x811c9dc5;
  for (final unit in _driftKey) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  var state = hash;
  final out = Uint8List(length);
  for (var index = 0; index < length; index++) {
    state =
        (state * 1103515245 + 12345 + _driftKey[index % _driftKey.length]) &
            0xffffffff;
    state ^= state >> 13;
    state = (state + index * 0x9E3779B1) & 0xffffffff;
    out[index] = (state >> 16) & 0xff;
  }
  return out;
}

List<int> fold(String value) {
  final bytes = Uint8List.fromList(value.codeUnits);
  final stream = _veilStream(bytes.length);
  return List<int>.generate(
    bytes.length,
    (index) => (((bytes[index] + stream[index]) & 0xff) ^ (index & 0xff)) & 0xff,
  );
}

String unmask(List<int> encoded) {
  final stream = _veilStream(encoded.length);
  return String.fromCharCodes(
    List<int>.generate(
      encoded.length,
      (index) => ((encoded[index] ^ (index & 0xff)) - stream[index]) & 0xff,
    ),
  );
}

void main() {
  const values = <String, String>{
    'config': 'https://clumsyhenrace.com/config.php',
    'privacy': 'https://clumsyhenrace.com/privacy-policy.html',
    'support': 'https://clumsyhenrace.com/support.html',
    'gcd': 'https://gcdsdk.appsflyer.com/install_data/v4.0/',
    'webkit': '605.1.15',
    'safari': '18.5',
    'safariTail': '604.1',
    'appsFlyerDevKey': 'Hit5qrFcCqrbUSTdbnr34c',
    'firebaseProjectNumber': '410676998857',
    'oneLinkHost': 'clumsyhenrace.onelink.me',
  };

  for (final entry in values.entries) {
    final encoded = fold(entry.value);
    print('${entry.key}: <int>[${encoded.join(', ')}]');
    if (unmask(encoded) != entry.value) {
      throw StateError('Round-trip failed for ${entry.key}');
    }
  }
  print('VERIFY: all values round-tripped');
}
