import 'dart:math';
import 'dart:ui';

/// A small physics particle used for feather bursts, dust puffs, sparkles and
/// win confetti. All effects are drawn in code — no extra art needed.
class Particle {
  Particle({
    required this.position,
    required this.velocity,
    required this.color,
    required this.size,
    required this.life,
    this.gravity = 900,
    this.spin = 0,
    this.rotation = 0,
    this.shape = ParticleShape.feather,
    this.drag = 1.6,
  }) : maxLife = life;

  Offset position;
  Offset velocity;
  Color color;
  double size;
  double life;
  final double maxLife;
  final double gravity;
  double spin;
  double rotation;
  final ParticleShape shape;
  final double drag;

  bool get isDead => life <= 0;

  /// 0..1 remaining lifetime, handy for fade/scale.
  double get t => (life / maxLife).clamp(0.0, 1.0);

  void update(double dt) {
    life -= dt;
    velocity = Offset(
      velocity.dx * (1 - drag * dt).clamp(0.0, 1.0),
      velocity.dy + gravity * dt,
    );
    position += velocity * dt;
    rotation += spin * dt;
  }
}

enum ParticleShape { feather, dot, confetti }

class ParticleSystem {
  final List<Particle> particles = [];
  final Random _rng = Random();

  void update(double dt) {
    for (final p in particles) {
      p.update(dt);
    }
    particles.removeWhere((p) => p.isDead);
  }

  void clear() => particles.clear();

  /// Explosive burst of feathers used on a crash.
  void featherBurst(Offset at, Color color, {int count = 18, double power = 1}) {
    for (var i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * pi * 2;
      final speed = (120 + _rng.nextDouble() * 320) * power;
      particles.add(Particle(
        position: at,
        velocity: Offset(cos(angle), sin(angle) - 0.6) * speed,
        color: color,
        size: 10 + _rng.nextDouble() * 12,
        life: 0.7 + _rng.nextDouble() * 0.7,
        gravity: 520,
        spin: (_rng.nextDouble() - 0.5) * 12,
        rotation: _rng.nextDouble() * pi,
        shape: ParticleShape.feather,
      ));
    }
    // A few bright specks for extra pop.
    for (var i = 0; i < count ~/ 2; i++) {
      final angle = _rng.nextDouble() * pi * 2;
      final speed = (80 + _rng.nextDouble() * 260) * power;
      particles.add(Particle(
        position: at,
        velocity: Offset(cos(angle), sin(angle)) * speed,
        color: const Color(0xFFFFF3D6),
        size: 3 + _rng.nextDouble() * 4,
        life: 0.4 + _rng.nextDouble() * 0.4,
        gravity: 300,
        shape: ParticleShape.dot,
      ));
    }
  }

  /// Little dust puff under a hen when it starts/stops or steps.
  void dust(Offset at) {
    for (var i = 0; i < 4; i++) {
      final angle = -pi / 2 + (_rng.nextDouble() - 0.5) * 1.4;
      final speed = 20 + _rng.nextDouble() * 50;
      particles.add(Particle(
        position: at,
        velocity: Offset(cos(angle), sin(angle)) * speed,
        color: const Color(0xFFC9A56A),
        size: 5 + _rng.nextDouble() * 6,
        life: 0.35 + _rng.nextDouble() * 0.3,
        gravity: -30,
        drag: 3,
        shape: ParticleShape.dot,
      ));
    }
  }

  /// Happy sparkle when a hen reaches its feeder.
  void sparkle(Offset at, Color color) {
    for (var i = 0; i < 12; i++) {
      final angle = _rng.nextDouble() * pi * 2;
      final speed = 60 + _rng.nextDouble() * 140;
      particles.add(Particle(
        position: at,
        velocity: Offset(cos(angle), sin(angle) - 0.4) * speed,
        color: i.isEven ? const Color(0xFFFFD23F) : color,
        size: 5 + _rng.nextDouble() * 6,
        life: 0.5 + _rng.nextDouble() * 0.4,
        gravity: 120,
        drag: 2,
        shape: ParticleShape.dot,
      ));
    }
  }

  /// Confetti rain from the top for the win screen.
  void confettiRain(Size size, {int count = 40}) {
    const colors = [
      Color(0xFFF6821F),
      Color(0xFFFFC42B),
      Color(0xFF7DB93B),
      Color(0xFFE23B3B),
      Color(0xFFFFF3D6),
    ];
    for (var i = 0; i < count; i++) {
      particles.add(Particle(
        position: Offset(_rng.nextDouble() * size.width, -20 - _rng.nextDouble() * size.height * 0.5),
        velocity: Offset((_rng.nextDouble() - 0.5) * 80, 60 + _rng.nextDouble() * 120),
        color: colors[_rng.nextInt(colors.length)],
        size: 8 + _rng.nextDouble() * 8,
        life: 1.6 + _rng.nextDouble() * 1.4,
        gravity: 120,
        drag: 0.4,
        spin: (_rng.nextDouble() - 0.5) * 10,
        rotation: _rng.nextDouble() * pi,
        shape: ParticleShape.confetti,
      ));
    }
  }
}
