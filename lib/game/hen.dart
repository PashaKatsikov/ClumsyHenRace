import 'dart:ui';

/// The four hen/feeder skins available as art.
enum HenColor { ginger, white, black, pink }

/// The four traffic lanes that meet at the central crossroad. Traffic is
/// offset to one side (like real roads) so parallel lanes never collide —
/// only a vertical hen meeting a horizontal hen in the crossing is a crash.
enum LaneId { down, up, right, left }

extension LaneInfo on LaneId {
  bool get isVertical => this == LaneId.down || this == LaneId.up;

  /// Fixed colour for each lane, so a hen always matches the feeder it walks to.
  /// Each of the four lanes now has a distinct colour (pink added), which makes
  /// the "match the colour" puzzle read instantly.
  HenColor get color {
    switch (this) {
      case LaneId.down:
        return HenColor.ginger;
      case LaneId.up:
        return HenColor.white;
      case LaneId.right:
        return HenColor.black;
      case LaneId.left:
        return HenColor.pink;
    }
  }
}

/// Runtime geometry for a lane, derived from the current canvas size.
class Lane {
  Lane({
    required this.id,
    required this.spawn,
    required this.feeder,
    required this.direction,
    required this.length,
    required this.facingRight,
  });

  final LaneId id;
  final Offset spawn;
  final Offset feeder;
  final Offset direction; // unit vector spawn -> feeder
  final double length; // pixels from spawn to feeder
  final bool facingRight;

  Offset positionAt(double dist) => spawn + direction * dist;
}

enum HenPhase { walking, eating, delivered }

/// A single hen travelling along a lane.
class Hen {
  Hen({
    required this.id,
    required this.lane,
    required this.color,
    this.isSmall = false,
    this.isDramaHen = false,
  });

  final int id;
  final Lane lane;
  final HenColor color;

  /// Chaos-only "chick": drawn smaller and walks noticeably faster.
  final bool isSmall;

  /// Chaos-only "star" hen: exactly once during its run (as it reaches the
  /// crossing) it triggers a single cinematic slow-mo + shake. [dramaFired]
  /// guards it so it can never happen more than once for this hen.
  final bool isDramaHen;
  bool dramaFired = false;

  double dist = 0; // pixels travelled from spawn
  bool stoppedByPlayer = false;
  bool blocked = false; // auto-stopped behind another hen
  HenPhase phase = HenPhase.walking;

  double eatTimer = 0;
  double stumbleTimer = 0; // >0 while stumbling
  double stumbleCooldown = 1.2; // seconds until it may stumble again
  double panic = 0; // 0..1 visual agitation near cross traffic
  double walkCycle = 0; // drives the waddle animation
  double spawnPop = 0; // 0..1 scale-in when appearing

  // Somersault jump (chaos): a lucky acrobatic leap that clears the crossing
  // and prevents a collision. While hopping the hen is invulnerable.
  bool hopping = false;
  double hopT = 0; // 0..1 progress through the jump
  static const double hopDuration = 0.7; // seconds

  /// Draw/collision size relative to a normal hen.
  double get sizeScale => isSmall ? 0.60 : 1.0;

  /// Walk speed relative to the current base speed.
  double get speedMul => isSmall ? 1.65 : 1.0;

  Offset get position => lane.positionAt(dist);

  bool get invulnerable => hopping;

  bool get isMoving =>
      phase == HenPhase.walking && !stoppedByPlayer && !blocked;
}
