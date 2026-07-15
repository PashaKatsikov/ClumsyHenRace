import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/game_assets.dart';
import 'game_engine.dart';
import 'hen.dart';
import 'particles.dart';

class GamePainter extends CustomPainter {
  GamePainter(this.engine) : super(repaint: engine);

  final GameEngine engine;
  final GameImages img = GameImages.instance;

  @override
  void paint(Canvas canvas, Size size) {
    engine.setSize(size);
    if (engine.lanes.isEmpty) return;

    _paintBackground(canvas, size);

    // Everything below shakes together on a crash.
    canvas.save();
    canvas.translate(engine.shakeOffset.dx, engine.shakeOffset.dy);

    _paintRoads(canvas, size);
    _paintFeeders(canvas);
    _paintHens(canvas);
    _paintParticles(canvas);

    canvas.restore();

    // Full-screen crash flash on top of everything.
    if (engine.flash > 0) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = Colors.white.withValues(alpha: engine.flash * 0.6),
      );
    }
  }

  void _paintBackground(Canvas canvas, Size size) {
    final image = img.bg;
    final src = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    final dst = _coverRect(image, size);
    canvas.drawImageRect(image, src, dst, Paint()..filterQuality = FilterQuality.medium);

    // Time-of-day tint.
    final tint = engine.tint;
    if (tint.a > 0) {
      canvas.drawRect(Offset.zero & size, Paint()..color = tint);
    }
    // Gentle night vignette for readability.
    if (engine.isNight) {
      final rect = Offset.zero & size;
      final paint = Paint()
        ..shader = RadialGradient(
          radius: 0.9,
          colors: [Colors.transparent, const Color(0x662A2E6B)],
          stops: const [0.62, 1],
        ).createShader(rect);
      canvas.drawRect(rect, paint);
    }
  }

  Rect _coverRect(ui.Image image, Size size) {
    final iw = image.width.toDouble();
    final ih = image.height.toDouble();
    final scale = max(size.width / iw, size.height / ih);
    final w = iw * scale;
    final h = ih * scale;
    return Rect.fromLTWH((size.width - w) / 2, (size.height - h) / 2, w, h);
  }

  void _paintRoads(Canvas canvas, Size size) {
    final tile = img.pathStraight;
    final roadHalf = engine.roadHalf;
    final center = engine.center;

    // Vertical road.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(
      center.dx - roadHalf,
      -1,
      center.dx + roadHalf,
      size.height + 1,
    ));
    _tileBand(canvas, tile, center.dx, -size.height * 0.15,
        size.height * 1.15, roadHalf);
    canvas.restore();

    // Horizontal road (same routine, rotated 90° about the crossing).
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(pi / 2);
    final halfLen = size.width * 0.62;
    canvas.clipRect(Rect.fromLTRB(-roadHalf, -halfLen, roadHalf, halfLen));
    _tileBand(canvas, tile, 0, -halfLen, halfLen, roadHalf, localCenterY: 0);
    canvas.restore();

    // Soft shadow ring around the crossing to seat the roads on the grass.
    final glow = Paint()
      ..color = const Color(0x22000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawCircle(center, roadHalf * 1.15, glow);
  }

  /// Tiles the straight dirt sprite down a vertical band centred at [cx],
  /// from [yStart] to [yEnd], with the band half-width [half].
  void _tileBand(Canvas canvas, ui.Image tile, double cx, double yStart,
      double yEnd, double half,
      {double? localCenterY}) {
    final aspect = tile.height / tile.width;
    final bandW = half * 2;
    final tileH = bandW * aspect;
    final src = Rect.fromLTWH(0, 0, tile.width.toDouble(), tile.height.toDouble());
    final paint = Paint()..filterQuality = FilterQuality.medium;
    var y = yStart;
    while (y < yEnd) {
      final dst = Rect.fromLTWH(cx - half, y, bandW, tileH);
      canvas.drawImageRect(tile, src, dst, paint);
      y += tileH;
    }
  }

  void _paintFeeders(Canvas canvas) {
    // Only the active lanes have a feeder on the field.
    for (final id in engine.activeLanes) {
      final lane = engine.lanes[id];
      if (lane == null) continue;
      final image = _feederImage(id.color);
      _drawShadow(canvas, lane.feeder + Offset(0, engine.feederDrawH * 0.34),
          engine.feederDrawH * 0.55);
      _drawSprite(canvas, image, lane.feeder, engine.feederDrawH,
          anchorY: 0.5);
    }
  }

  void _paintHens(Canvas canvas) {
    // Draw far hens first so nearer ones overlap correctly.
    final sorted = [...engine.hens]..sort((a, b) => a.position.dy.compareTo(b.position.dy));
    for (final hen in sorted) {
      _paintHen(canvas, hen);
    }
  }

  void _paintHen(Canvas canvas, Hen hen) {
    final image = _henImage(hen.color);
    final pos = hen.position;
    final h = engine.henDrawH * hen.sizeScale;

    final moving = hen.isMoving;
    final t = hen.walkCycle;

    // Somersault leap: rise in an arc while spinning a full turn, and cast a
    // smaller, fainter shadow the higher it flies.
    double lift = 0;
    double hopSpin = 0;
    double hopScale = 1;
    if (hen.hopping) {
      final p = hen.hopT.clamp(0.0, 1.0);
      final arc = sin(pi * p);
      lift = arc * engine.henDrawH * 1.05;
      hopSpin = (hen.lane.facingRight ? 1 : -1) * p * 2 * pi;
      hopScale = 1 + arc * 0.12;
    }

    // Shadow (shrinks/fades as the hen leaps).
    final shadowFactor = 1 - (lift / (engine.henDrawH * 1.3)).clamp(0.0, 0.6);
    _drawShadow(canvas, pos + Offset(0, h * 0.06), h * 0.42 * shadowFactor,
        opacity: 0.20 * shadowFactor + 0.02);

    // Waddle: sway + bob while walking; nervous shiver while stopped; extra
    // agitation when panicking near cross traffic.
    double rotation;
    double bob;
    if (hen.hopping) {
      rotation = 0;
      bob = 0;
    } else if (moving) {
      rotation = sin(t) * 0.10 + hen.panic * sin(t * 3.2) * 0.12;
      bob = -(sin(t * 2).abs()) * h * 0.06;
    } else if (hen.phase == HenPhase.eating) {
      rotation = sin(t * 3) * 0.05;
      bob = -(sin(t * 6).abs()) * h * 0.04; // pecking
    } else {
      // stopped by player or blocked -> anxious little shiver
      final s = DateTime.now().millisecondsSinceEpoch / 90.0;
      rotation = sin(s) * (0.05 + hen.panic * 0.12);
      bob = 0;
    }

    if (hen.stumbleTimer > 0) {
      rotation += sin(t * 20) * 0.2; // trip wobble
    }

    final pop = Curves.easeOutBack.transform(hen.spawnPop.clamp(0.0, 1.0));

    _drawSprite(
      canvas,
      image,
      pos + Offset(0, bob - lift),
      h,
      rotation: rotation + hopSpin,
      scale: pop * hopScale,
      flipX: !hen.lane.facingRight,
      anchorY: 0.82,
    );

    if (!hen.hopping) _paintHenBadge(canvas, hen, pos + Offset(0, bob), h);
  }

  void _paintHenBadge(Canvas canvas, Hen hen, Offset pos, double h) {
    if (hen.phase != HenPhase.walking) return;
    final top = pos + Offset(0, -h * 0.92);
    if (hen.stoppedByPlayer) {
      _drawBadge(canvas, top, const Color(0xFFE23B3B), h * 0.20, exclaim: true);
    } else if (hen.panic > 0.45) {
      // sweat drop when about to collide
      final drop = pos + Offset(h * 0.28, -h * 0.55);
      final paint = Paint()..color = const Color(0xFF6EC6FF);
      final path = Path()
        ..moveTo(drop.dx, drop.dy - h * 0.10)
        ..quadraticBezierTo(drop.dx + h * 0.07, drop.dy, drop.dx, drop.dy + h * 0.03)
        ..quadraticBezierTo(drop.dx - h * 0.07, drop.dy, drop.dx, drop.dy - h * 0.10);
      canvas.drawPath(path, paint);
    }
  }

  void _drawBadge(Canvas canvas, Offset center, Color color, double r,
      {bool exclaim = false}) {
    canvas.drawCircle(center, r + 2, Paint()..color = Colors.white);
    canvas.drawCircle(center, r, Paint()..color = color);
    if (exclaim) {
      final barPaint = Paint()..color = Colors.white;
      final barW = r * 0.30;
      final rrect = RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: center - Offset(0, r * 0.14), width: barW, height: r * 0.7),
        Radius.circular(barW),
      );
      canvas.drawRRect(rrect, barPaint);
      canvas.drawCircle(center + Offset(0, r * 0.42), barW * 0.6, barPaint);
    }
  }

  void _paintParticles(Canvas canvas) {
    for (final p in engine.particles.particles) {
      final paint = Paint()..color = p.color.withValues(alpha: p.t.clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(p.position.dx, p.position.dy);
      canvas.rotate(p.rotation);
      switch (p.shape) {
        case ParticleShape.dot:
          canvas.drawCircle(Offset.zero, p.size * 0.5 * p.t, paint);
          break;
        case ParticleShape.confetti:
          canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.5),
            paint,
          );
          break;
        case ParticleShape.feather:
          final path = Path()
            ..moveTo(0, -p.size * 0.5)
            ..quadraticBezierTo(p.size * 0.4, 0, 0, p.size * 0.5)
            ..quadraticBezierTo(-p.size * 0.4, 0, 0, -p.size * 0.5);
          canvas.drawPath(path, paint);
          break;
      }
      canvas.restore();
    }
  }

  void _drawShadow(Canvas canvas, Offset center, double radius,
      {double opacity = 0.20}) {
    canvas.drawOval(
      Rect.fromCenter(center: center, width: radius * 2, height: radius * 0.7),
      Paint()
        ..color = Colors.black.withValues(alpha: opacity.clamp(0.0, 1.0))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
  }

  void _drawSprite(
    Canvas canvas,
    ui.Image image,
    Offset center,
    double targetHeight, {
    double rotation = 0,
    double scale = 1,
    bool flipX = false,
    double anchorY = 0.5,
    Paint? paint,
  }) {
    final aspect = image.width / image.height;
    final h = targetHeight;
    final w = h * aspect;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (rotation != 0) canvas.rotate(rotation);
    canvas.scale(scale * (flipX ? -1 : 1), scale);
    final dst = Rect.fromLTWH(-w / 2, -h * anchorY, w, h);
    final src = Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
    canvas.drawImageRect(
      image,
      src,
      dst,
      paint ?? (Paint()..filterQuality = FilterQuality.medium),
    );
    canvas.restore();
  }

  ui.Image _henImage(HenColor c) {
    switch (c) {
      case HenColor.ginger:
        return img.henGinger;
      case HenColor.white:
        return img.henWhite;
      case HenColor.black:
        return img.henBlack;
      case HenColor.pink:
        return img.henPink;
    }
  }

  ui.Image _feederImage(HenColor c) {
    switch (c) {
      case HenColor.ginger:
        return img.feederGinger;
      case HenColor.white:
        return img.feederWhite;
      case HenColor.black:
        return img.feederBlack;
      case HenColor.pink:
        return img.feederPink;
    }
  }

  @override
  bool shouldRepaint(covariant GamePainter oldDelegate) => false;
}
