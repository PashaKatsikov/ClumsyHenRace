import 'dart:math';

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
  static const _kGamesPlayed = 'games_played';
  static const _kTotalDeliveries = 'total_deliveries';
  static const _kPlayerPortrait = 'player_portrait_path';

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

  /// Absolute path of the photo on the player card, or null when none is set.
  String? get playerPortraitPath => _prefs.getString(_kPlayerPortrait);

  Future<void> setPlayerPortraitPath(String? path) => path == null
      ? _prefs.remove(_kPlayerPortrait)
      : _prefs.setString(_kPlayerPortrait, path);

  bool get hasSeenTutorial => _prefs.getBool(_kSeenTutorial) ?? false;

  Future<void> setSeenTutorial() => _prefs.setBool(_kSeenTutorial, true);

  int totalStars(int levelCount) {
    var total = 0;
    for (var i = 0; i < levelCount; i++) {
      total += starsForLevel(i);
    }
    return total;
  }

  /// Number of levels that have been cleared at least once (1+ stars).
  int levelsCompleted(int levelCount) {
    var n = 0;
    for (var i = 0; i < levelCount; i++) {
      if (starsForLevel(i) > 0) n++;
    }
    return n;
  }

  /// Number of levels finished with a perfect 3-star rating.
  int perfectLevels(int levelCount) {
    var n = 0;
    for (var i = 0; i < levelCount; i++) {
      if (starsForLevel(i) >= 3) n++;
    }
    return n;
  }

  /// The level "Play Next Level" should open: the first unlocked level that
  /// still has no stars, otherwise the furthest unlocked level.
  int nextLevelId(int levelCount) {
    final maxU = min(maxUnlockedLevel, levelCount - 1);
    for (var i = 0; i <= maxU; i++) {
      if (starsForLevel(i) == 0) return i;
    }
    return maxU;
  }

  // --- lifetime stats ---
  int get gamesPlayed => _prefs.getInt(_kGamesPlayed) ?? 0;
  int get totalDeliveries => _prefs.getInt(_kTotalDeliveries) ?? 0;

  /// Record the end of a run (win or lose) for the Statistics screen.
  Future<void> recordGameEnd({required int deliveries}) async {
    await _prefs.setInt(_kGamesPlayed, gamesPlayed + 1);
    if (deliveries > 0) {
      await _prefs.setInt(_kTotalDeliveries, totalDeliveries + deliveries);
    }
  }
}
