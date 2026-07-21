import 'package:flutter/foundation.dart';

/// Debug-only logger. The closure AND its string literals are stripped from
/// release builds by the surrounding `assert`, so no relay tag ships in the
/// release binary (see gray_part_mixing_review §2).
void relayTrace(String Function() build) {
  assert(() {
    debugPrint(build());
    return true;
  }());
}
