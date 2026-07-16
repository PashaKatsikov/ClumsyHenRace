import 'dart:math';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../core/haptics.dart';
import 'hen.dart';
import 'level.dart';
import 'particles.dart';

enum GamePhase { ready, running, paused, won, lost }

/// Simulates the crossroad: hens walk their lanes automatically, queue behind
/// each other, and the player taps a hen to stop/resume it so vertical and
/// horizontal traffic never meet in the crossing.
class GameEngine extends ChangeNotifier {
  GameEngine();

  final ParticleSystem particles = ParticleSystem();
  final Random _rng = Random();

  // --- configuration for the current run ---
  GameMode mode = GameMode.campaign;
  Level? level;

  // --- world geometry (recomputed from canvas size) ---
  Size size = Size.zero;
  final Map<LaneId, Lane> lanes = {};
  Offset center = Offset.zero;
  double laneOffset = 0;
  double roadHalf = 0;
  double henDrawH = 0;
  double feederDrawH = 0;
  double collisionRadius = 0;
  double minGap = 0;
  double panicRadius = 0;
  double baseSpeedPx = 0;

  // --- runtime state ---
  GamePhase phase = GamePhase.ready;
  final List<Hen> hens = [];
  double clock = 0; // seconds since the run started
  int _spawnIndex = 0;
  int _nextHenId = 0;
  int delivered = 0;
  int totalToDeliver = 0;
  int score = 0; // chaos mode

  // chaos scheduling
  double _chaosSpawnTimer = 0;

  // --- chaos special-effect tuning (deliberately rare treats) ---
  // Small, fast "chick": chance per chaos spawn, set from the difficulty.
  double _smallHenChance = 0;
  // "Drama hen": chance per chaos spawn to become the hen that plays a single
  // slow-mo + shake as it crosses. Set from the difficulty.
  double _dramaHenChance = 0;
  // Somersault save: a rare lucky leap that turns an imminent crash into a
  // dodge. Gated by a cooldown so it never feels routine.
  static const double _somersaultChance = 0.15;
  static const double _somersaultCooldownTime = 6.0;
  double _somersaultCooldown = 0;
  // Cinematic slow-mo + shake: handled exactly like the small "chick" — a hen
  // has a small chance at spawn to become a "drama hen" and will then trigger
  // the effect exactly once, when it reaches the crossing (see [_moveHens]).

  // Race-style start countdown (3 -> 2 -> 1 -> GO!).
  double countdown = 0;
  double goFlash = 0;

  // --- chaos configuration ---
  ChaosDifficulty chaosDifficulty = ChaosDifficulty.hard;
  List<LaneId> activeLanes = const [
    LaneId.down,
    LaneId.right,
    LaneId.up,
    LaneId.left,
  ];

  // presentation
  double shake = 0;
  Offset shakeOffset = Offset.zero;
  double slowmo = 1; // time scale
  double _slowmoTimer = 0;
  Offset? crashPoint;
  double flash = 0; // white flash on crash 0..1

  // star result for campaign
  int earnedStars = 0;

  Color get tint => level?.chapter.tint ?? const Color(0x00000000);
  bool get isNight => level?.chapter == Chapter.night;

  void configure({
    required GameMode mode,
    Level? level,
    ChaosDifficulty chaosDifficulty = ChaosDifficulty.hard,
  }) {
    this.mode = mode;
    this.level = level;
    this.chaosDifficulty = chaosDifficulty;
    if (mode == GameMode.campaign && level != null) {
      activeLanes = level.lanes;
    } else {
      activeLanes = chaosDifficulty.lanes;
    }
    _smallHenChance =
        mode == GameMode.chaos ? chaosDifficulty.smallHenChance : 0;
    _dramaHenChance =
        mode == GameMode.chaos ? chaosDifficulty.dramaHenChance : 0;
  }

  void setSize(Size newSize) {
    if (newSize == size || newSize.isEmpty) return;
    size = newSize;
    _recomputeGeometry();
  }

  void _recomputeGeometry() {
    final w = size.width;
    final h = size.height;
    final shortest = min(w, h);

    henDrawH = shortest * 0.17;
    feederDrawH = shortest * 0.26;
    collisionRadius = henDrawH * 0.60;
    minGap = henDrawH * 0.98;
    panicRadius = shortest * 0.24;
    laneOffset = shortest * 0.058;
    roadHalf = laneOffset + henDrawH * 0.62;

    center = Offset(w / 2, h * 0.46);
    final xDown = center.dx + laneOffset;
    final xUp = center.dx - laneOffset;
    final yRight = center.dy - laneOffset;
    final yLeft = center.dy + laneOffset;

    Lane build(LaneId id, Offset spawn, Offset feeder, bool facingRight) {
      final delta = feeder - spawn;
      final len = delta.distance;
      return Lane(
        id: id,
        spawn: spawn,
        feeder: feeder,
        direction: len == 0 ? Offset.zero : delta / len,
        length: len,
        facingRight: facingRight,
      );
    }

    lanes
      ..clear()
      ..[LaneId.down] =
          build(LaneId.down, Offset(xDown, -h * 0.12), Offset(xDown, h * 0.85), true)
      ..[LaneId.up] =
          build(LaneId.up, Offset(xUp, h * 1.12), Offset(xUp, h * 0.185), false)
      ..[LaneId.right] =
          build(LaneId.right, Offset(-w * 0.16, yRight), Offset(w * 0.85, yRight), true)
      ..[LaneId.left] =
          build(LaneId.left, Offset(w * 1.16, yLeft), Offset(w * 0.15, yLeft), false);

    _updateBaseSpeed();
  }

  void _updateBaseSpeed() {
    final h = size.height;
    if (mode == GameMode.campaign) {
      baseSpeedPx = (level?.speed ?? 0.18) * h;
    } else if (chaosDifficulty == ChaosDifficulty.easy) {
      baseSpeedPx = (0.14 + min(0.11, score * 0.0028)) * h;
    } else {
      baseSpeedPx = (0.17 + min(0.16, score * 0.004)) * h;
    }
  }

  void start() {
    hens.clear();
    particles.clear();
    clock = 0;
    _spawnIndex = 0;
    _nextHenId = 0;
    delivered = 0;
    score = 0;
    _chaosSpawnTimer = 0.4;
    shake = 0;
    shakeOffset = Offset.zero;
    slowmo = 1;
    _slowmoTimer = 0;
    crashPoint = null;
    flash = 0;
    earnedStars = 0;
    _somersaultCooldown = 0;
    countdown = 3.0;
    goFlash = 0;
    phase = GamePhase.running;
    totalToDeliver =
        mode == GameMode.campaign ? (level?.henCount ?? 0) : 0;
    _updateBaseSpeed();
    notifyListeners();
  }

  void pause() {
    if (phase == GamePhase.running) {
      phase = GamePhase.paused;
      notifyListeners();
    }
  }

  void resume() {
    if (phase == GamePhase.paused) {
      phase = GamePhase.running;
      notifyListeners();
    }
  }

  /// Toggle stop/go on the hen closest to the tap.
  void handleTapDown(Offset point) {
    if (phase != GamePhase.running) return;
    Hen? nearest;
    var best = double.infinity;
    final tapR = henDrawH * 0.9;
    for (final hen in hens) {
      if (hen.phase != HenPhase.walking || hen.hopping) continue;
      final d = (hen.position - point).distance;
      if (d < best && d < tapR) {
        best = d;
        nearest = hen;
      }
    }
    if (nearest != null) {
      nearest.stoppedByPlayer = !nearest.stoppedByPlayer;
      Haptics.selection();
      particles.dust(nearest.position + Offset(0, henDrawH * 0.35));
      notifyListeners();
    }
  }

  void update(double dtRaw) {
    if (phase != GamePhase.running) {
      // Still animate confetti/feathers on end screens.
      if (phase == GamePhase.won || phase == GamePhase.lost) {
        particles.update(dtRaw);
        _decayPresentation(dtRaw);
        notifyListeners();
      }
      return;
    }

    // Race start countdown: hold the world still until "GO!".
    if (countdown > 0) {
      final prevCeil = countdown.ceil();
      countdown -= dtRaw;
      if (countdown <= 0) {
        countdown = 0;
        goFlash = 0.7;
        Haptics.medium();
      } else if (countdown.ceil() != prevCeil) {
        Haptics.light();
      }
      notifyListeners();
      return;
    }
    if (goFlash > 0) goFlash = max(0, goFlash - dtRaw);

    // Slow-motion easing.
    if (_slowmoTimer > 0) {
      _slowmoTimer -= dtRaw;
      slowmo = 0.35;
    } else {
      slowmo = min(1, slowmo + dtRaw * 2);
    }
    final dt = dtRaw * slowmo;

    clock += dt;
    _spawnLogic(dt);
    _moveHens(dt);
    _applyFollowing();
    _computePanic();
    _checkCollisions(dt);
    _deliverAndCleanup();
    particles.update(dtRaw);
    _decayPresentation(dtRaw);
    _checkEnd();

    notifyListeners();
  }

  void _decayPresentation(double dt) {
    if (shake > 0) {
      shake = max(0, shake - dt * 3.2);
      final mag = shake * henDrawH * 0.5;
      shakeOffset = Offset(
        (_rng.nextDouble() - 0.5) * mag,
        (_rng.nextDouble() - 0.5) * mag,
      );
    } else {
      shakeOffset = Offset.zero;
    }
    if (flash > 0) flash = max(0, flash - dt * 2.5);
  }

  void _spawnLogic(double dt) {
    if (mode == GameMode.campaign) {
      final spawns = level!.spawns;
      while (_spawnIndex < spawns.length && spawns[_spawnIndex].time <= clock) {
        _spawnHen(spawns[_spawnIndex].lane);
        _spawnIndex++;
      }
    } else {
      _chaosSpawnTimer -= dt;
      if (_chaosSpawnTimer <= 0) {
        final small = _rng.nextDouble() < _smallHenChance;
        _spawnHen(
          activeLanes[_rng.nextInt(activeLanes.length)],
          small: small,
        );
        final interval = chaosDifficulty == ChaosDifficulty.easy
            ? max(1.0, 2.4 - score * 0.03)
            : max(0.6, 1.85 - score * 0.035);
        _chaosSpawnTimer = interval;
        _updateBaseSpeed();
      }
    }
  }

  void _spawnHen(LaneId laneId, {bool small = false}) {
    final lane = lanes[laneId];
    if (lane == null) return;
    // A drama hen uses the same rarity as the small chick and, once per run,
    // will play a single slow-mo + shake as it crosses the intersection.
    final dramaHen =
        mode == GameMode.chaos && _rng.nextDouble() < _dramaHenChance;
    hens.add(Hen(
      id: _nextHenId++,
      lane: lane,
      color: laneId.color,
      isSmall: small,
      isDramaHen: dramaHen,
    ));
  }

  void _moveHens(double dt) {
    final stumbleChance = level?.stumbleChance ?? (mode == GameMode.chaos ? 0.05 : 0);
    for (final hen in hens) {
      if (hen.spawnPop < 1) {
        hen.spawnPop = min(1, hen.spawnPop + dt * 4);
      }
      if (hen.phase != HenPhase.walking) continue;

      // Somersault leap: sail forward (boosted) and invulnerable until landed.
      if (hen.hopping) {
        hen.hopT += dt / Hen.hopDuration;
        hen.dist += baseSpeedPx * hen.speedMul * 2.5 * dt;
        hen.walkCycle += dt * 10;
        if (hen.hopT >= 1) {
          hen.hopping = false;
          hen.hopT = 0;
          particles.dust(hen.position + Offset(0, henDrawH * hen.sizeScale * 0.35));
        }
        continue;
      }

      // Drama hen: play its one and only slow-mo + shake as it reaches the
      // crossing. [dramaFired] guarantees it happens at most once per hen.
      if (hen.isDramaHen &&
          !hen.dramaFired &&
          (hen.position - center).distance < roadHalf) {
        hen.dramaFired = true;
        _triggerDrama();
      }

      // Clumsy stumble handling. [stumbleChance] is an expected rate PER SECOND
      // (so we multiply by dt, not by dt*60 which was ~60x too frequent and made
      // nearly every hen stumble). A long cooldown makes a second stumble on the
      // same hen very unlikely, so it stays an occasional clumsy moment.
      if (hen.stumbleTimer > 0) {
        hen.stumbleTimer -= dt;
      } else {
        hen.stumbleCooldown -= dt;
        if (hen.stumbleCooldown <= 0 &&
            hen.isMoving &&
            _rng.nextDouble() < stumbleChance * dt) {
          hen.stumbleTimer = 0.45;
          hen.stumbleCooldown = 3.0 + _rng.nextDouble() * 2.0;
          particles.dust(hen.position + Offset(0, henDrawH * 0.35));
        }
      }

      if (hen.stoppedByPlayer) continue;

      var speed = baseSpeedPx * hen.speedMul;
      if (hen.stumbleTimer > 0) speed *= 0.18;
      hen.dist += speed * dt;
      hen.walkCycle += dt * (6 + speed / henDrawH);

      // Speedy chicks kick up a little dust trail.
      if (hen.isSmall && hen.isMoving && _rng.nextDouble() < dt * 6) {
        particles.dust(hen.position + Offset(0, henDrawH * hen.sizeScale * 0.35));
      }
    }
  }

  void _applyFollowing() {
    // Keep a safe gap behind the hen ahead on the same lane (prevents
    // same-lane pile-ups; only cross traffic can crash).
    final byLane = <LaneId, List<Hen>>{};
    for (final hen in hens) {
      if (hen.phase == HenPhase.delivered) continue;
      byLane.putIfAbsent(hen.lane.id, () => []).add(hen);
    }
    for (final group in byLane.values) {
      group.sort((a, b) => b.dist.compareTo(a.dist));
      for (var i = 1; i < group.length; i++) {
        final leader = group[i - 1];
        final hen = group[i];
        // A leaping hen ignores the queue and can't block others.
        if (hen.hopping) {
          hen.blocked = false;
          continue;
        }
        final gap = minGap * (leader.sizeScale + hen.sizeScale) * 0.5;
        final maxDist = leader.dist - gap;
        if (hen.dist > maxDist) {
          hen.dist = maxDist;
          hen.blocked = true;
        } else {
          hen.blocked = false;
        }
      }
      if (group.isNotEmpty) group.first.blocked = false;
    }
  }

  void _computePanic() {
    for (final hen in hens) {
      if (hen.phase != HenPhase.walking || hen.hopping) {
        hen.panic = max(0, hen.panic - 0.05);
        continue;
      }
      var nearest = double.infinity;
      for (final other in hens) {
        if (identical(other, hen)) continue;
        if (other.lane.id.isVertical == hen.lane.id.isVertical) continue;
        if (other.phase != HenPhase.walking) continue;
        final d = (other.position - hen.position).distance;
        if (d < nearest) nearest = d;
      }
      final target = nearest < panicRadius
          ? (1 - nearest / panicRadius).clamp(0.0, 1.0)
          : 0.0;
      hen.panic += (target - hen.panic) * 0.2;
    }
  }

  void _checkCollisions(double dt) {
    _somersaultCooldown = max(0, _somersaultCooldown - dt);

    for (var i = 0; i < hens.length; i++) {
      final a = hens[i];
      if (a.phase != HenPhase.walking || a.invulnerable) continue;
      for (var j = i + 1; j < hens.length; j++) {
        final b = hens[j];
        if (b.phase != HenPhase.walking || b.invulnerable) continue;
        // Only crossing traffic can collide.
        if (a.lane.id.isVertical == b.lane.id.isVertical) continue;

        final d = (a.position - b.position).distance;
        final r = collisionRadius * (a.sizeScale + b.sizeScale) * 0.5;
        if (d < r) {
          // Chaos: a rare acrobatic somersault can save the day.
          if (mode == GameMode.chaos &&
              _somersaultCooldown <= 0 &&
              _rng.nextDouble() < _somersaultChance) {
            _somersault(a, b);
            _somersaultCooldown = _somersaultCooldownTime;
            return;
          }
          _crash(a, b);
          return;
        }
      }
    }
  }

  /// Turn an imminent crash into a lucky leap: the more agile hen somersaults
  /// over the other and clears the crossing unharmed.
  void _somersault(Hen a, Hen b) {
    Hen jumper;
    if (a.isMoving && !b.isMoving) {
      jumper = a;
    } else if (b.isMoving && !a.isMoving) {
      jumper = b;
    } else {
      jumper = b.speedMul >= a.speedMul ? b : a;
    }
    jumper.stoppedByPlayer = false;
    jumper.hopping = true;
    jumper.hopT = 0.0001;
    particles.dust(jumper.position + Offset(0, henDrawH * jumper.sizeScale * 0.35));
    Haptics.light();
  }

  void _triggerDrama() {
    _slowmoTimer = max(_slowmoTimer, 0.55);
    shake = max(shake, 0.45);
    Haptics.medium();
  }

  void _crash(Hen a, Hen b) {
    final at = (a.position + b.position) / 2;
    crashPoint = at;
    particles.featherBurst(at, _colorOf(a.color), count: 16, power: 1.2);
    particles.featherBurst(at, _colorOf(b.color), count: 16, power: 1.2);
    shake = 1.0;
    flash = 0.8;
    Haptics.heavy();
    phase = GamePhase.lost;
  }

  void _deliverAndCleanup() {
    for (final hen in hens) {
      if (hen.phase == HenPhase.walking && hen.dist >= hen.lane.length) {
        hen.dist = hen.lane.length;
        hen.phase = HenPhase.eating;
        hen.eatTimer = 0.55;
        particles.sparkle(hen.lane.feeder, _colorOf(hen.color));
        Haptics.light();
      } else if (hen.phase == HenPhase.eating) {
        hen.eatTimer -= 1 / 60;
        if (hen.eatTimer <= 0) {
          hen.phase = HenPhase.delivered;
          delivered++;
          score++;
          if (mode == GameMode.chaos) _updateBaseSpeed();
        }
      }
    }
    hens.removeWhere((h) => h.phase == HenPhase.delivered);
  }

  void _checkEnd() {
    if (mode != GameMode.campaign) return;
    if (phase != GamePhase.running) return;
    if (_spawnIndex >= level!.spawns.length && hens.isEmpty) {
      earnedStars = _computeStars();
      // Brief celebratory slow-mo already handled per delivery; go to win.
      phase = GamePhase.won;
      Haptics.medium();
    }
  }

  int _computeStars() {
    final lvl = level!;
    final travel = lanes[LaneId.down]!.length / baseSpeedPx;
    final gold = lvl.lastSpawnTime + travel * 1.30;
    final silver = lvl.lastSpawnTime + travel * 1.85;
    if (clock <= gold) return 3;
    if (clock <= silver) return 2;
    return 1;
  }

  Color _colorOf(HenColor c) {
    switch (c) {
      case HenColor.ginger:
        return const Color(0xFFD9873C);
      case HenColor.white:
        return const Color(0xFFF7F1E6);
      case HenColor.black:
        return const Color(0xFF3A3A3E);
      case HenColor.pink:
        return const Color(0xFFF06EA0);
    }
  }
}
