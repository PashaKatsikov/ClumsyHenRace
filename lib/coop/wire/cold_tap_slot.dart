import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../coop_settings.dart';

/// One-shot mailbox for the destination a notification tap carried while the
/// app was not running.
///
/// `SceneDelegate` writes it into `UserDefaults` under
/// `flutter.coop_cold_tap`; the `flutter.` prefix is what bridges UserDefaults
/// to SharedPreferences, so the Dart side omits it.
class ColdTapSlot {
  static const String _slot = 'coop_cold_tap';

  /// Returns the stashed destination and clears the slot in the same pass, so a
  /// stale URL can never be replayed on a later launch.
  static Future<String?> take() async {
    if (!Platform.isIOS) return null;
    try {
      final store = await SharedPreferences.getInstance();
      final stashed = store.getString(_slot)?.trim();
      if (stashed == null || stashed.isEmpty) return null;
      await store.remove(_slot);
      return CoopSettings.acceptsDestination(stashed) ? stashed : null;
    } catch (_) {
      return null;
    }
  }
}
