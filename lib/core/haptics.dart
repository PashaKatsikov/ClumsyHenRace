import 'package:flutter/services.dart';

import 'storage.dart';

/// Thin wrapper so every call respects the player's haptics setting.
/// Used as the game's "juice" feedback since no audio assets are provided.
class Haptics {
  Haptics._();

  static bool get _on => Storage.instance.hapticsEnabled;

  static void light() {
    if (_on) HapticFeedback.lightImpact();
  }

  static void medium() {
    if (_on) HapticFeedback.mediumImpact();
  }

  static void heavy() {
    if (_on) HapticFeedback.heavyImpact();
  }

  static void selection() {
    if (_on) HapticFeedback.selectionClick();
  }
}
