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

// Convenience aliases for compact level authoring.
const _d = LaneId.down;
const _u = LaneId.up;
const _r = LaneId.right;
const _l = LaneId.left;

/// The hand-tuned campaign. Difficulty grows in three clear stages:
/// 2 lanes (Morning) -> 3 lanes (Noon) -> 4 lanes (Sunset & Night), plus
/// tighter timing, faster walking and (later) clumsy stumbles. Every level
/// only spawns hens on its active lanes.
const List<Level> kCampaign = [
  // ---- Morning: 2 lanes (ginger + black) ----
  Level(
    id: 0,
    title: 'First Cluck',
    chapter: Chapter.morning,
    laneCount: 2,
    speed: 0.15,
    stumbleChance: 0,
    spawns: [Spawn(0.4, _d), Spawn(2.8, _r), Spawn(5.2, _d)],
  ),
  Level(
    id: 1,
    title: "Two's Company",
    chapter: Chapter.morning,
    laneCount: 2,
    speed: 0.16,
    stumbleChance: 0,
    spawns: [Spawn(0.4, _d), Spawn(2.1, _r), Spawn(3.9, _d), Spawn(5.6, _r)],
  ),
  Level(
    id: 2,
    title: 'Morning Traffic',
    chapter: Chapter.morning,
    laneCount: 2,
    speed: 0.17,
    stumbleChance: 0,
    spawns: [
      Spawn(0.4, _d),
      Spawn(1.7, _r),
      Spawn(3.1, _d),
      Spawn(4.5, _r),
      Spawn(5.9, _d),
    ],
  ),
  // ---- Noon: 3 lanes (adds white) ----
  Level(
    id: 3,
    title: 'Enter the Whites',
    chapter: Chapter.day,
    laneCount: 3,
    speed: 0.18,
    stumbleChance: 0,
    spawns: [
      Spawn(0.4, _d),
      Spawn(1.6, _r),
      Spawn(2.9, _u),
      Spawn(4.2, _d),
      Spawn(5.5, _r),
    ],
  ),
  Level(
    id: 4,
    title: 'Three-Way Stop',
    chapter: Chapter.day,
    laneCount: 3,
    speed: 0.19,
    stumbleChance: 0.02,
    spawns: [
      Spawn(0.3, _u),
      Spawn(1.3, _r),
      Spawn(2.3, _d),
      Spawn(3.4, _u),
      Spawn(4.4, _r),
      Spawn(5.5, _d),
    ],
  ),
  Level(
    id: 5,
    title: 'Noon Rush',
    chapter: Chapter.day,
    laneCount: 3,
    speed: 0.20,
    stumbleChance: 0.03,
    spawns: [
      Spawn(0.3, _d),
      Spawn(1.0, _r),
      Spawn(1.9, _u),
      Spawn(2.9, _d),
      Spawn(3.7, _r),
      Spawn(4.7, _u),
      Spawn(5.7, _d),
    ],
  ),
  // ---- Sunset: 4 lanes (adds pink) ----
  Level(
    id: 6,
    title: 'Full House',
    chapter: Chapter.sunset,
    laneCount: 4,
    speed: 0.21,
    stumbleChance: 0.03,
    spawns: [
      Spawn(0.4, _d),
      Spawn(1.4, _r),
      Spawn(2.4, _u),
      Spawn(3.4, _l),
      Spawn(4.5, _d),
      Spawn(5.5, _r),
    ],
  ),
  Level(
    id: 7,
    title: 'Golden Cross',
    chapter: Chapter.sunset,
    laneCount: 4,
    speed: 0.22,
    stumbleChance: 0.05,
    spawns: [
      Spawn(0.3, _r),
      Spawn(1.0, _d),
      Spawn(1.9, _l),
      Spawn(2.7, _u),
      Spawn(3.6, _r),
      Spawn(4.4, _d),
      Spawn(5.3, _l),
    ],
  ),
  Level(
    id: 8,
    title: 'Sundown Scramble',
    chapter: Chapter.sunset,
    laneCount: 4,
    speed: 0.23,
    stumbleChance: 0.06,
    spawns: [
      Spawn(0.3, _d),
      Spawn(0.9, _r),
      Spawn(1.7, _u),
      Spawn(2.4, _l),
      Spawn(3.3, _d),
      Spawn(4.1, _r),
      Spawn(5.0, _u),
      Spawn(5.8, _l),
    ],
  ),
  // ---- Night: 4 lanes, fastest + clumsiest ----
  Level(
    id: 9,
    title: 'Moonlit Madness',
    chapter: Chapter.night,
    laneCount: 4,
    speed: 0.24,
    stumbleChance: 0.07,
    spawns: [
      Spawn(0.3, _d),
      Spawn(0.9, _r),
      Spawn(1.5, _u),
      Spawn(2.2, _l),
      Spawn(3.0, _d),
      Spawn(3.7, _r),
      Spawn(4.5, _u),
      Spawn(5.2, _l),
    ],
  ),
  Level(
    id: 10,
    title: 'Night Shift',
    chapter: Chapter.night,
    laneCount: 4,
    speed: 0.25,
    stumbleChance: 0.09,
    spawns: [
      Spawn(0.3, _r),
      Spawn(0.8, _d),
      Spawn(1.5, _l),
      Spawn(2.1, _u),
      Spawn(2.9, _r),
      Spawn(3.6, _d),
      Spawn(4.3, _l),
      Spawn(5.0, _u),
      Spawn(5.8, _r),
    ],
  ),
  Level(
    id: 11,
    title: 'The Big Race',
    chapter: Chapter.night,
    laneCount: 4,
    speed: 0.26,
    stumbleChance: 0.10,
    spawns: [
      Spawn(0.3, _d),
      Spawn(0.8, _r),
      Spawn(1.4, _u),
      Spawn(1.9, _l),
      Spawn(2.6, _d),
      Spawn(3.2, _r),
      Spawn(3.9, _u),
      Spawn(4.5, _l),
      Spawn(5.3, _d),
      Spawn(6.0, _r),
    ],
  ),
];
