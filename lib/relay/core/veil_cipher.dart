import 'dart:typed_data';

/// Position-keyed keystream cipher for the relay layer's stored secrets.
///
/// The keystream is seeded from [_driftKey] with an FNV-1a fold, then advanced
/// with a per-byte LCG + golden-ratio walk. Each cipher byte mixes the
/// keystream with a position mask, so identical plaintext bytes never encode to
/// the same value. This algorithm is intentionally unique to this app — do NOT
/// reuse it verbatim in a sibling build (see gray_part_mixing_review).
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

/// Decodes a byte array produced by `tool/encode_relay_values.dart` back to its
/// original string. Empty input returns an empty string.
String unmaskBytes(List<int> encoded) {
  if (encoded.isEmpty) return '';
  final stream = _veilStream(encoded.length);
  final plain = Uint8List(encoded.length);
  for (var index = 0; index < encoded.length; index++) {
    plain[index] = ((encoded[index] ^ (index & 0xff)) - stream[index]) & 0xff;
  }
  return String.fromCharCodes(plain);
}
