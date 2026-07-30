import 'package:flutter/foundation.dart';

/// Debug-only trace. Both the closure and the string literals it builds are
/// dropped from release builds by the enclosing `assert`, so no tag from this
/// layer ends up in the shipped binary.
void whisper(String Function() compose) {
  assert(() {
    debugPrint(compose());
    return true;
  }());
}
