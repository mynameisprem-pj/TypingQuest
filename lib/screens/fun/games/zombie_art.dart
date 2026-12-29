import 'dart:math';
import 'package:flutter/material.dart';
import '../arcade/arcade_game.dart';

enum ZombieType { normal, fast, tank, freeze, bomb }

class Zombie extends WordTarget {
  Zombie(super.word, super.x, super.y, this.type, this.speed, this.walkCycle);
  final ZombieType type;
  final double speed;
  double walkCycle;
  bool get dying => done;

  Color get skinColor => switch (type) {
        ZombieType.normal => const Color(0xFF6B8C3E),
        ZombieType.fast => const Color(0xFF3E7A8C),
        ZombieType.tank => const Color(0xFF8C3E3E),
        ZombieType.freeze => const Color(0xFF3E8C7A),
        ZombieType.bomb => const Color(0xFF8C6B3E),
      };

  Color get wordColor => switch (type) {
        ZombieType.normal => const Color(0xFFAAFF66),
        ZombieType.fast => const Color(0xFF66DDFF),
        ZombieType.tank => const Color(0xFFFF6666),
        ZombieType.freeze => const Color(0xFF66FFEE),
        ZombieType.bomb => const Color(0xFFFFCC44),
      };
}

/// Figures and scenery for Zombie Survival.
class ZombieArt {
  static final _p = Paint();

  static void drawBase(Canvas canvas, Size size,
      {required double baseX,
      required double turretAngle,
      required int baseHp,
      required int maxHp}) {
    final H = size.height;
    final bx = baseX;

    // Base platform
    _p
      ..color = const Color(0xFF1A2E1A)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, H * 0.22, bx + 30, H * 0.6),
        const Radius.circular(6),
      ),
      _p,
    );

    // Wall detail
    _p.color = const Color(0xFF2A4A2A);
    for (double y = H * 0.25; y < H * 0.82; y += 24) {
      canvas.drawRect(Rect.fromLTWH(2, y, bx + 20, 2), _p);
    }

    // HP bar background
    const barW = 70.0;
    const barH = 8.0;
    final barX = max(8.0, bx * 0.5 - barW * 0.5);
    final barY = H * 0.18;
    _p.color = Colors.red.withValues(alpha: 0.25);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(barX, barY, barW, barH), const Radius.circular(4)),
      _p,
    );
    final hpFrac = (baseHp / maxHp).clamp(0.0, 1.0);
    _p.color = hpFrac > 0.5 ? const Color(0xFF88FF44) : const Color(0xFFFF4444);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(barX, barY, barW * hpFrac, barH), const Radius.circular(4)),
      _p,
    );

    // Turret barrel
    canvas.save();
    canvas.translate(bx + 38, H * 0.5);
    canvas.rotate(turretAngle);
    _p
      ..color = const Color(0xFF4CAF50)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset.zero, const Offset(28, 0), _p);
    _p.style = PaintingStyle.fill;
    _p.color = const Color(0xFF2E7D32);
    canvas.drawCircle(Offset.zero, 14, _p);
    _p.color = const Color(0xFF4CAF50);
    canvas.drawCircle(Offset.zero, 10, _p);
    canvas.restore();
  }

  static void drawZombie(Canvas canvas, Zombie z, double pulse) {
    final walk = sin(z.walkCycle);
    final col  = z.skinColor;
    final sz   = z.type == ZombieType.tank ? 1.35 : 1.0;

    // Special types stand out
    if (z.type == ZombieType.freeze || z.type == ZombieType.bomb) {
      softGlow(canvas, Offset(0, -10 * sz), 46 * sz,
          z.wordColor.withValues(alpha: 0.35 + pulse * 0.2));
    }

    // Shadow
    _p.color = Colors.black.withValues(alpha: 0.35);
    canvas.drawOval(Rect.fromCenter(center: Offset(0, 10 * sz), width: 30 * sz, height: 8), _p);

    // Legs
    _p
      ..color = const Color(0xFF212121)
      ..strokeWidth = (5 * sz)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(-5 * sz, 8 * sz), Offset(-9 * sz + walk * 6,  22 * sz), _p);
    canvas.drawLine(Offset( 5 * sz, 8 * sz), Offset( 9 * sz - walk * 6,  22 * sz), _p);

    // Body
    _p
      ..color = col.withValues(alpha: 0.9)
      ..style = PaintingStyle.fill;
    final bodyPath = Path()
      ..moveTo(-12 * sz, -8 * sz)
      ..lineTo(-11 * sz,  8 * sz)
      ..lineTo( 11 * sz,  8 * sz)
      ..lineTo( 12 * sz, -8 * sz)
      ..close();
    canvas.drawPath(bodyPath, _p);

    // Arms
    _p
      ..color = col
      ..strokeWidth = (4 * sz)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    // Outstretched zombie arms (classic zombie pose)
    canvas.drawLine(Offset(-12 * sz, -2 * sz), Offset(-24 * sz - walk * 4, -8 * sz + walk * 3), _p);
    canvas.drawLine(Offset( 12 * sz, -2 * sz), Offset( 24 * sz + walk * 4, -8 * sz - walk * 3), _p);

    // Head
    _p
      ..color = col.withValues(alpha: 0.85)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(0, -20 * sz), 12 * sz, _p);

    // Eyes
    _p.color = z.type == ZombieType.freeze
        ? const Color(0xFF66FFEE)
        : z.type == ZombieType.bomb
        ? const Color(0xFFFFCC44)
        : const Color(0xFFFF4444);
    canvas.drawCircle(Offset(-4 * sz, -22 * sz), 3 * sz, _p);
    canvas.drawCircle(Offset( 4 * sz, -22 * sz), 3 * sz, _p);
  }
}

class GraveyardPainter extends CustomPainter {
  final double screenW, screenH;
  GraveyardPainter(this.screenW, this.screenH);

  // Cached gradient shader – rebuilt only when size changes
  static Shader? _cachedBgShader;
  static Size    _cachedSize = Size.zero;

  @override
  void paint(Canvas canvas, Size size) {
    // Rebuild gradient only when the canvas size changes
    if (size != _cachedSize) {
      _cachedBgShader = const LinearGradient(
        begin: Alignment.topCenter,
        end:   Alignment.bottomCenter,
        colors: [Color(0xFF0D1A0A), Color(0xFF1A2E10), Color(0xFF0A1208)],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      _cachedSize = size;
    }
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..shader = _cachedBgShader,
    );

    final groundY = size.height * 0.85;
    final p = Paint();

    // Ground
    p.color = const Color(0xFF0A1A06);
    canvas.drawRect(Rect.fromLTRB(0, groundY, size.width, size.height), p);

    // Ground line
    p
      ..color = const Color(0xFF2A4A1A)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(0, groundY), Offset(size.width, groundY), p);

    // Distant trees silhouette
    p
      ..color = const Color(0xFF0A1208)
      ..style = PaintingStyle.fill;
    final rng = Random(42);
    for (double x = 40; x < size.width; x += 55 + rng.nextDouble() * 30) {
      final h = 60 + rng.nextDouble() * 80;
      final w = 18 + rng.nextDouble() * 22;
      final path = Path()
        ..moveTo(x, groundY)
        ..lineTo(x - w * 0.5, groundY - h * 0.45)
        ..lineTo(x - w * 0.3, groundY - h * 0.45)
        ..lineTo(x - w * 0.4, groundY - h * 0.7)
        ..lineTo(x - w * 0.2, groundY - h * 0.7)
        ..lineTo(x,            groundY - h)
        ..lineTo(x + w * 0.2, groundY - h * 0.7)
        ..lineTo(x + w * 0.4, groundY - h * 0.7)
        ..lineTo(x + w * 0.3, groundY - h * 0.45)
        ..lineTo(x + w * 0.5, groundY - h * 0.45)
        ..close();
      canvas.drawPath(path, p);
    }

    // Lane dividers (subtle)
    p
      ..color = const Color(0xFF1A2E14).withValues(alpha: 0.5)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    for (final ly in [size.height * 0.28, size.height * 0.52, size.height * 0.76]) {
      canvas.drawLine(Offset(0, ly + 18), Offset(size.width, ly + 18), p);
    }
  }

  @override
  bool shouldRepaint(GraveyardPainter o) =>
      o.screenW != screenW || o.screenH != screenH;
}
