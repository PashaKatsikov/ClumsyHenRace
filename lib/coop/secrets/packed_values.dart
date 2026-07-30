import 'dart:convert';
import 'dart:typed_data';

/// Unpacks the values stored in [CoopSettings].
///
/// Storage form is a plain base64 string masked with a bundle-derived key —
/// standard `dart:convert` decoding plus a single XOR pass, nothing custom.
/// The mask MUST stay byte-identical to `tool/pack_coop_values.dart`.
const String _maskSeed = 'com.clumsyhenrace.clumsyhenracegame#coop24';

final Uint8List _mask = Uint8List.fromList(utf8.encode(_maskSeed));

/// Returns the original string for a value produced by
/// `dart run tool/pack_coop_values.dart`. Empty input yields an empty string,
/// and a malformed value degrades to empty rather than throwing — a broken
/// value must disable the coop layer, never crash the game.
String openPacked(String packed) {
  if (packed.isEmpty) return '';
  try {
    final masked = base64Decode(packed);
    final plain = Uint8List(masked.length);
    for (var i = 0; i < masked.length; i++) {
      plain[i] = masked[i] ^ _mask[i % _mask.length];
    }
    return utf8.decode(plain);
  } catch (_) {
    return '';
  }
}
