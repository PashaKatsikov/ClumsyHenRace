import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

/// Reads (and clears) the cold-start push URL that SceneDelegate stashed in
/// UserDefaults under `flutter.chr_launch_link`. The `flutter.` prefix bridges
/// UserDefaults ↔ SharedPreferences, so the Dart key here omits it.
class LaunchLinkReader {
  static const String _dartKey = 'chr_launch_link';

  static Future<String?> consume() async {
    if (!Platform.isIOS) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString(_dartKey)?.trim();
      if (value == null || value.isEmpty) return null;
      await prefs.remove(_dartKey);
      return value;
    } catch (_) {
      return null;
    }
  }
}
