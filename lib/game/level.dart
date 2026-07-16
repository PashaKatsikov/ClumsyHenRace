import 'dart:math';
import 'dart:ui';

import 'hen.dart';

enum GameMode { campaign, chaos }

/// The active lanes for a given "difficulty size". Two lanes (one vertical +
/// one horizontal) still create a crossing to manage; three and four lanes add
/// more colours and conflicts. The order matters: colours are revealed as the
/// player progresses (ginger, black, white, pink).
List<LaneId> activeLanesFor(int count) {
  const order = [LaneId.down, LaneId.right, LaneId.up, LaneId.left];
  return order.sublist(0, count.clamp(2, 4));
}

/// Chaos Run difficulty. Easy keeps to two lanes and a gentler pace; Hard uses
/// all four lanes and ramps up faster, with the occasional speedy chick.
enum ChaosDifficulty { easy, hard }

extension ChaosDifficultyInfo on ChaosDifficulty {
  String get label => this == ChaosDifficulty.easy ? 'Easy' : 'Hard';

  int get laneCount => this == ChaosDifficulty.easy ? 2 : 4;

  List<LaneId> get lanes => activeLanesFor(laneCount);

  /// Chance a spawned hen is a small, fast chick.
  double get smallHenChance => this == ChaosDifficulty.easy ? 0.0 : 0.10;

  /// Chance a spawned hen is a "drama hen" that plays one slow-mo + shake as it
  /// crosses. Kept low so the flourish stays a rare treat.
  double get dramaHenChance => this == ChaosDifficulty.easy ? 0.07 : 0.10;
}

/// Time-of-day chapters give the campaign a sense of progress and let us tint
/// the same farm background four different ways — narrative for free.
enum Chapter { morning, day, sunset, night }

extension ChapterInfo on Chapter {
  String get label {
    switch (this) {
      case Chapter.morning:
        return 'Morning';
      case Chapter.day:
        return 'Noon';
      case Chapter.sunset:
        return 'Sunset';
      case Chapter.night:
        return 'Night';
    }
  }

  /// Colour multiplied over the farm background to sell the time of day.
  Color get tint {
    switch (this) {
      case Chapter.morning:
        return const Color(0x22FFE08A);
      case Chapter.day:
        return const Color(0x00000000);
      case Chapter.sunset:
        return const Color(0x33FF7A2F);
      case Chapter.night:
        return const Color(0x552A2E6B);
    }
  }
}

/// A single hen release: [time] seconds after the level starts, on [lane].
class Spawn {
  const Spawn(this.time, this.lane);
  final double time;
  final LaneId lane;
}

class Level {
  const Level({
    required this.id,
    required this.title,
    required this.chapter,
    required this.laneCount,
    required this.speed,
    required this.stumbleChance,
    required this.spawns,
  });

  final int id;
  final String title;
  final Chapter chapter;

  /// How many lanes (and therefore colours) are active this level: 2, 3 or 4.
  final int laneCount;

  /// Hen travel speed as a fraction of screen height per second.
  final double speed;

  /// Probability per second that a moving hen briefly stumbles ("clumsy").
  final double stumbleChance;

  final List<Spawn> spawns;

  List<LaneId> get lanes => activeLanesFor(laneCount);

  int get henCount => spawns.length;
  double get lastSpawnTime =>
      spawns.isEmpty ? 0 : spawns.map((s) => s.time).reduce((a, b) => a > b ? a : b);
}

/// Fun, hand-picked names for the 50 campaign levels, grouped by chapter.
const List<String> _kLevelTitles = [
  // Morning (2 lanes) — 10
  'First Cluck', "Two's Company", 'Morning Stroll', 'Dewy Dash', 'Sunrise Steps',
  'Coop Wake-Up', 'Feather Shuffle', 'Early Birds', 'Barnyard Bustle',
  "Rooster's Call",
  // Noon (3 lanes) — 14
  'Enter the Whites', "Three's a Crowd", 'Midday Muddle', 'Noon Rush',
  'Crossing Guards', 'Cluck Traffic', 'Hen Highway', 'Peck Order',
  'Sunny Standoff', 'Lunchtime Lanes', 'Busy Bantams', 'Corn Crossing',
  'High Noon', 'Feathered Frenzy',
  // Sunset (4 lanes) — 13
  'Full House', 'Golden Cross', 'Amber Alley', 'Dusk Dash', 'Sunset Scramble',
  'Four-Way Fuss', 'Copper Coop', 'Evening Express', 'Twilight Tangle',
  'Crimson Crossing', 'Last Light', 'Roost Rush', 'Horizon Hustle',
  // Night (4 lanes) — 13
  'Moonlit Madness', 'Night Shift', 'Starlit Scramble', "Owl's Watch",
  'Midnight Muddle', 'Lantern Lanes', 'Nocturnal Nerves', 'Coop After Dark',
  'Silent Sprint', 'Moonbeam Melee', 'Graveyard Shift', 'Final Feathers',
  'The Big Race',
];

/// The full 50-level campaign, generated with a smooth, deterministic
/// difficulty curve so every playthrough is identical. Difficulty grows in
/// clear stages: 2 lanes (Morning) -> 3 lanes (Noon) -> 4 lanes (Sunset &
/// Night), with tighter timing, faster walking and (later) clumsy stumbles.
final List<Level> kCampaign = _buildCampaign();

const int _kLevelCount = 50;

List<Level> _buildCampaign() {
  final levels = <Level>[];
  for (var i = 0; i < _kLevelCount; i++) {
    final chapter = i < 10
        ? Chapter.morning
        : i < 24
            ? Chapter.day
            : i < 37
                ? Chapter.sunset
                : Chapter.night;
    final laneCount = i < 10
        ? 2
        : i < 24
            ? 3
            : 4;

    final p = i / (_kLevelCount - 1); // 0..1 overall progress
    final speed = double.parse((0.15 + p * 0.15).toStringAsFixed(3));
    final stumble = p < 0.2
        ? 0.0
        : double.parse(((p - 0.2) * 0.16).clamp(0.0, 0.11).toStringAsFixed(3));
    final henCount = 3 + (p * 11).round(); // 3..14

    final active = activeLanesFor(laneCount);
    final interval = 1.5 - p * 0.9; // seconds between spawns: 1.5 -> 0.6
    final rng = Random(1000 + i); // deterministic per level

    final spawns = <Spawn>[];
    var t = 0.45;
    LaneId? last;
    for (var h = 0; h < henCount; h++) {
      var lane = active[rng.nextInt(active.length)];
      // Keep crossings frequent: mostly avoid two hens in a row on one lane.
      if (lane == last && active.length > 1 && rng.nextDouble() < 0.7) {
        final others = active.where((l) => l != last).toList();
        lane = others[rng.nextInt(others.length)];
      }
      last = lane;
      spawns.add(Spawn(double.parse(t.toStringAsFixed(2)), lane));
      t += interval * (0.8 + rng.nextDouble() * 0.5);
    }

    levels.add(Level(
      id: i,
      title: _kLevelTitles[i],
      chapter: chapter,
      laneCount: laneCount,
      speed: speed,
      stumbleChance: stumble,
      spawns: spawns,
    ));
  }
  return levels;
}
