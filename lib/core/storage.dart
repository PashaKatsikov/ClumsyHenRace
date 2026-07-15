import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight persistence for progress, stars, best endless score and settings.
class Storage {
  Storage._(this._prefs);

  final SharedPreferences _prefs;

  static Storage? _instance;
  static Storage get instance => _instance!;

  static Future<void> init() async {
    _instance ??= Storage._(await SharedPreferences.getInstance());
  }

  static const _kStarsPrefix = 'stars_level_';
  static const _kMaxUnlocked = 'max_unlocked_level';
  static const _kBestChaos = 'best_chaos_score';
  static const _kHaptics = 'haptics_enabled';
  static const _kSeenTutorial = 'seen_tutorial';

  int starsForLevel(int levelId) => _prefs.getInt('$_kStarsPrefix$levelId') ?? 0;

  Future<void> setStarsForLevel(int levelId, int stars) async {
    final current = starsForLevel(levelId);
    if (stars > current) {
      await _prefs.setInt('$_kStarsPrefix$levelId', stars);
    }
  }

  /// Highest level index (0-based) the player is allowed to enter.
  int get maxUnlockedLevel => _prefs.getInt(_kMaxUnlocked) ?? 0;

  Future<void> unlockLevel(int levelId) async {
    if (levelId > maxUnlockedLevel) {
      await _prefs.setInt(_kMaxUnlocked, levelId);
    }
  }

  /// Best endless score per difficulty. [difficultyKey] is the enum name
  /// (e.g. "easy" / "hard").
  int bestChaosScore(String difficultyKey) =>
      _prefs.getInt('${_kBestChaos}_$difficultyKey') ?? 0;

  Future<void> setBestChaosScore(String difficultyKey, int score) async {
    if (score > bestChaosScore(difficultyKey)) {
      await _prefs.setInt('${_kBestChaos}_$difficultyKey', score);
    }
  }

  bool get hapticsEnabled => _prefs.getBool(_kHaptics) ?? true;

  Future<void> setHapticsEnabled(bool value) =>
      _prefs.setBool(_kHaptics, value);

  bool get hasSeenTutorial => _prefs.getBool(_kSeenTutorial) ?? false;

  Future<void> setSeenTutorial() => _prefs.setBool(_kSeenTutorial, true);

  int totalStars(int levelCount) {
    var total = 0;
    for (var i = 0; i < levelCount; i++) {
      total += starsForLevel(i);
    }
    return total;
  }
}
