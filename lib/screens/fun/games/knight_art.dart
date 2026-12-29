import 'dart:math';
import 'package:flutter/material.dart';
import '../arcade/arcade_game.dart';

enum EnemyType        { soldier, archer, troll, armored }
enum GamePhase { playing, bossEntry, bossFight }

class Enemy extends WordTarget {
  Enemy(super.word, super.x, super.y, this.type, this.speed, this.hp);
  final EnemyType type;
  final double speed;
  int hp;
  double walkT = 0;
  double arrowCooldown = 0;
  bool get dying => done;
  double get dyingT => gone;
}

/// A fireball to cut down by typing its letter. The boss also breathes ones
/// without a letter, which cannot be stopped.
class Fireball extends WordTarget {
  Fireball(super.word, super.x, super.y, this.vx, this.vy);
  double vx, vy;
  double rot = 0;
  String get letter => word;
  bool get dying => done;
  double get dyingT => gone;
}

class Arrow {
  double x, y, vx, vy;
  bool spent = false;
  Arrow({required this.x, required this.y, required this.vx, required this.vy});
}

class CastleCrack {
  final Offset a, b;
  CastleCrack(this.a, this.b);
}

class KnightState {
  final double x, y, slashT, slashDir, idleT;
  final int combo;
  const KnightState({
    required this.x, required this.y, required this.slashT,
    required this.slashDir, required this.idleT, required this.combo,
  });
}

class DragonState {
  final double x, y, wingT, hp;
  final bool breathing;
  final GamePhase phase;
  const DragonState({
    required this.x, required this.y, required this.wingT,
    required this.hp, required this.breathing, required this.phase,
  });
}

// ═══════════════════════════════════════════════════════════════════════════
//  BACKGROUND PAINTER  (repaints only on torch / crack / hp changes)
// ═══════════════════════════════════════════════════════════════════════════
class CastleScenePainter extends CustomPainter {
  final double torchT;
  final List<CastleCrack> cracks;
  final int castleHp, castleMaxHp;
  CastleScenePainter(this.torchT, this.cracks, this.castleHp, this.castleMaxHp);

  static final _rng = Random(7);
  static final List<_Star> _stars = List.generate(
    45,
    (i) => _Star(_rng.nextDouble(), _rng.nextDouble() * 0.5,
                 0.5 + _rng.nextDouble() * 1.8, _rng.nextDouble()),
  );

  // Cache background gradient shader – only rebuild on size change
  static Shader? _bgShader;
  static Size    _bgShaderSize = Size.zero;

  @override
  void paint(Canvas canvas, Size size) {
    final W = size.width;
    final H = size.height;
    final groundY = H * 0.72;

    if (size != _bgShaderSize) {
      _bgShader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: const [Color(0xFF04060F), Color(0xFF0D0A24), Color(0xFF1A0A14), Color(0xFF2E0A0A)],
        stops: const [0, 0.4, 0.7, 1],
      ).createShader(Rect.fromLTWH(0, 0, W, H));
      _bgShaderSize = size;
    }
    canvas.drawRect(Rect.fromLTWH(0, 0, W, H), Paint()..shader = _bgShader);

    // Stars
    final starP = Paint();
    for (final s in _stars) {
      final tw = 0.3 + 0.7 * sin(torchT * 0.3 + s.twinkle * pi * 2);
      starP.color = Colors.white.withValues(alpha: tw * 0.7);
      canvas.drawCircle(Offset(s.x * W, s.y * H), s.r, starP);
    }

    _drawMoon(canvas, W * 0.78, H * 0.1);

    _drawMountains(canvas, size, groundY);
    _drawGround(canvas, size, groundY);
    _drawCastle(canvas, size, groundY);

    // Cracks
    final crackP = Paint()
      ..color = Colors.black.withValues(alpha: 0.7)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    for (final c in cracks) {
      canvas.drawLine(c.a, c.b, crackP);
    }

  }

  void _drawMoon(Canvas canvas, double x, double y) {
    softGlow(canvas, Offset(x, y), 80, Colors.amber.withValues(alpha: 0.25));
    canvas.drawCircle(Offset(x, y), 32, Paint()..color = const Color(0xFFF5E6B0));
    canvas.drawCircle(Offset(x + 10, y - 5), 28, Paint()..color = const Color(0xFF100820));
    final craterP = Paint()..color = const Color(0xFFE8D898).withValues(alpha: 0.5);
    for (final c in [Offset(x - 8, y + 6), Offset(x + 2, y - 10)]) {
      canvas.drawCircle(c, 4, craterP);
    }
  }

  void _drawMountains(Canvas canvas, Size size, double groundY) {
    final p = Paint()..color = const Color(0xFF080616);
    final path = Path()..moveTo(0, groundY);
    const peaks = [0.05, 0.18, 0.28, 0.4, 0.52, 0.62, 0.74, 0.85, 0.95, 1.05];
    const hs    = [0.68, 0.56, 0.63, 0.52, 0.6, 0.66, 0.58, 0.64, 0.7, 0.72];
    for (int i = 0; i < peaks.length - 1; i++) {
      final mx = (peaks[i] + peaks[i + 1]) / 2 * size.width;
      final my = (hs[i] + hs[i + 1]) / 2 * size.height;
      path.quadraticBezierTo(peaks[i] * size.width, hs[i] * size.height, mx, my);
    }
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.close();
    canvas.drawPath(path, p);
  }

  void _drawGround(Canvas canvas, Size size, double groundY) {
    canvas.drawRect(Rect.fromLTRB(0, groundY, size.width, size.height),
        Paint()..color = const Color(0xFF120C08));
    final stonePaint = Paint()..color = const Color(0xFF2A1F16);
    final stoneLine  = Paint()
      ..color = const Color(0xFF0A0806) ..strokeWidth = 1 ..style = PaintingStyle.stroke;
    const rows = 3;
    const cols = 14;
    final sw = size.width / cols;
    final sh = (size.height - groundY) / rows;
    for (int r = 0; r < rows; r++) {
      for (int c = 0; c < cols; c++) {
        final offset = (r % 2 == 0) ? 0.0 : sw * 0.5;
        final rect = Rect.fromLTWH(c * sw + offset - sw * 0.5, groundY + r * sh, sw - 2, sh - 2);
        final rr = RRect.fromRectAndRadius(rect, const Radius.circular(2));
        canvas.drawRRect(rr, stonePaint);
        canvas.drawRRect(rr, stoneLine);
      }
    }
    // Ground glow
    canvas.drawRect(
      Rect.fromLTWH(0, groundY, size.width, 40),
      Paint()..shader = LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [const Color(0xFFFF3D00).withValues(alpha: 0.12), Colors.transparent],
      ).createShader(Rect.fromLTWH(0, groundY, size.width, 40)),
    );
  }

  void _drawCastle(Canvas canvas, Size size, double groundY) {
    final dmgFrac  = castleHp / castleMaxHp;
    final stoneCol = Color.lerp(const Color(0xFF3E2C1A), const Color(0xFF554033), dmgFrac)!;
    final darkCol  = Color.lerp(const Color(0xFF1A0E08), const Color(0xFF2E2018), dmgFrac)!;

    final sp = Paint()..color = stoneCol;
    final dp = Paint()..color = darkCol;
    const cx = 0.0;
    final baseY = groundY;

    // Tower
    canvas.drawRect(Rect.fromLTWH(cx, baseY - 200, 80, 200), sp);
    // Battlements
    for (int i = 0; i < 4; i++) {
      canvas.drawRect(Rect.fromLTWH(cx + i * 20, baseY - 220, 14, 24), sp);
    }
    // Gate
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(cx + 22, baseY - 70, 36, 55), const Radius.circular(18)),
      Paint()..color = const Color(0xFF0A0604),
    );
    // Window
    canvas.drawRect(Rect.fromLTWH(cx + 28, baseY - 140, 24, 32), dp);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(cx + 30, baseY - 138, 20, 28), const Radius.circular(10)),
      Paint()..color = const Color(0xFFFF6D00).withValues(alpha: 0.35),
    );
    // Side wall
    canvas.drawRect(Rect.fromLTWH(cx + 80, baseY - 100, size.width * 0.18, 100), sp);
    // Wall battlements
    for (int i = 0; i < 5; i++) {
      canvas.drawRect(Rect.fromLTWH(cx + 82 + i * 22, baseY - 116, 14, 18), sp);
    }
    // Stone lines
    final linePaint = Paint()..color = darkCol.withValues(alpha: 0.6) ..strokeWidth = 1;
    for (int r = 1; r < 10; r++) {
      canvas.drawLine(Offset(cx, baseY - r * 20), Offset(cx + 80, baseY - r * 20), linePaint);
    }
    // Damage glow
    if (dmgFrac < 0.5) {
      canvas.drawRect(
        Rect.fromLTWH(cx, baseY - 200, 80, 200),
        Paint()
          ..color = const Color(0xFFFF3D00).withValues(alpha: (0.5 - dmgFrac) * 0.5),
      );
    }
  }

  static void drawTorch(Canvas canvas, double x, double y, double t) {
    final bPaint = Paint()..color = const Color(0xFF4A3520);
    canvas.drawRect(Rect.fromLTWH(x - 3, y, 6, 14), bPaint);
    canvas.drawRect(Rect.fromLTWH(x - 5, y + 10, 10, 4), bPaint);
    final intensity = 0.55 + 0.45 * sin(t);
    softGlow(canvas, Offset(x, y - 4), 40,
        const Color(0xFFFF6D00).withValues(alpha: intensity * 0.45));
    for (final c in [
      [const Color(0xFFFFD600), 5.0],
      [const Color(0xFFFF6D00), 7.0],
      [const Color(0xFFFF1744), 4.0],
    ]) {
      final fl = sin(t * 1.4 + (c[1] as double)) * 3;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x + fl, y - 8), width: c[1] as double, height: 14),
        Paint()..color = (c[0] as Color).withValues(alpha: intensity),
      );
    }
  }

  @override
  bool shouldRepaint(CastleScenePainter o) {
    // Quantise torchT to ~8 fps flicker so bg doesn't repaint every frame
    final qt  = (torchT * 8).floor();
    final oqt = (o.torchT * 8).floor();
    return qt != oqt || o.castleHp != castleHp || o.cracks.length != cracks.length;
  }
}

class _Star {
  final double x, y, r, twinkle;
  _Star(this.x, this.y, this.r, this.twinkle);
}

// ═══════════════════════════════════════════════════════════════════════════
//  MAIN GAME PAINTER  (single unified painter – replaces per-enemy widgets)
// ═══════════════════════════════════════════════════════════════════════════
class BattlePainter extends CustomPainter {
  final List<Enemy>        enemies;
  final List<Fireball>     fireballs;
  final List<Arrow>        arrows;
  final KnightState       knight;
  final DragonState       dragon;
  final double groundY, pulse, castleX, screenW;

  BattlePainter({
    required this.enemies, required this.fireballs, required this.arrows,
    required this.knight,
    required this.dragon, required this.groundY, required this.pulse,
    required this.castleX, required this.screenW,
  });

  static final _p = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    _drawArrows(canvas);
    _drawEnemies(canvas);
    _drawFireballs(canvas);
    _drawDragon(canvas, size);
    _drawKnight(canvas);
  }

  // ── Arrows ─────────────────────────────────────────────────────────────────
  void _drawArrows(Canvas canvas) {
    _p
      ..color = const Color(0xFF8D6E63)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    for (final a in arrows) {
      final angle = atan2(a.vy, a.vx);
      canvas.save();
      canvas.translate(a.x, a.y);
      canvas.rotate(angle);
      canvas.drawLine(const Offset(-12, 0), const Offset(12, 0), _p);
      canvas.drawLine(const Offset(8,  0), const Offset(4, -4), _p);
      canvas.drawLine(const Offset(8,  0), const Offset(4,  4), _p);
      canvas.restore();
    }
  }

  // ── Enemies ────────────────────────────────────────────────────────────────
  void _drawEnemies(Canvas canvas) {
    for (final e in enemies) {
      final opacity = e.dying ? (1 - e.dyingT).clamp(0.0, 1.0) : 1.0;
      canvas.save();
      canvas.translate(e.x, e.y);
      if (e.dying) {
        canvas.translate(e.dyingT * 20, 0);
        canvas.rotate(e.dyingT * 0.8);
      }
      _drawEnemy(canvas, e, opacity);
      canvas.restore();
    }
  }

  void _drawEnemy(Canvas canvas, Enemy e, double opacity) {


    final bc = {
      EnemyType.soldier: const Color(0xFF5D4037),
      EnemyType.archer:  const Color(0xFF2E7D32),
      EnemyType.troll:   const Color(0xFF4A148C),
      EnemyType.armored: const Color(0xFF37474F),
    }[e.type]!;

    final walkSin = sin(e.walkT) * 8;

    // Shadow
    _p
      ..color = Colors.black.withValues(alpha: 0.4 * opacity)
      ..style = PaintingStyle.fill;
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 4), width: 28, height: 8), _p);

    // Legs
    _p
      ..color = const Color(0xFF212121).withValues(alpha: opacity)
      ..strokeWidth = e.type == EnemyType.troll ? 8 : 5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(Offset(-6, 4), Offset(-8 + walkSin, 20), _p);
    canvas.drawLine(Offset( 6, 4), Offset( 8 - walkSin, 20), _p);

    // Body
    final sz = e.type == EnemyType.troll ? 1.4 : e.type == EnemyType.armored ? 1.15 : 1.0;
    final bodyPath = Path()
      ..moveTo(-11 * sz, -8)
      ..lineTo(-10 * sz,  6)
      ..lineTo( 10 * sz,  6)
      ..lineTo( 11 * sz, -8)
      ..close();
    _p
      ..color = bc.withValues(alpha: opacity)
      ..style = PaintingStyle.fill;
    canvas.drawPath(bodyPath, _p);

    if (e.type == EnemyType.armored) {
      _p
        ..color = const Color(0xFF546E7A).withValues(alpha: opacity)
        ..style = PaintingStyle.stroke ..strokeWidth = 1.5;
      canvas.drawRect(Rect.fromLTWH(-10, -6, 20, 12), _p);
      _p.style = PaintingStyle.fill;
    }

    // Arms
    _p
      ..color = bc.withValues(alpha: opacity)
      ..strokeWidth = e.type == EnemyType.troll ? 7 : 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    if (e.type == EnemyType.archer) {
      canvas.drawLine(const Offset(-10, -4), const Offset(-22, 4), _p);
      final bowP = Paint()
        ..color = const Color(0xFF8D6E63).withValues(alpha: opacity)
        ..strokeWidth = 2 ..style = PaintingStyle.stroke;
      canvas.drawPath(Path()..moveTo(-22, -8)..quadraticBezierTo(-30, 2, -22, 12), bowP);
      canvas.drawLine(const Offset(-22, 2), Offset(-22 + walkSin * 0.3, 2),
          Paint()..color = const Color(0xFF8D6E63).withValues(alpha: opacity)
            ..strokeWidth = 1.5 ..style = PaintingStyle.stroke);
    } else {
      canvas.drawLine(const Offset(-10, -4), const Offset(-22, 4), _p);
      canvas.drawLine(const Offset( 10, -4), const Offset( 22, 4), _p);
      final wpnP = Paint()
        ..color = const Color(0xFFBDBDBD).withValues(alpha: opacity)
        ..strokeWidth = 3 ..strokeCap = StrokeCap.round ..style = PaintingStyle.stroke;
      if (e.type == EnemyType.troll) {
        canvas.drawLine(const Offset(22, 4), const Offset(36, -14), wpnP..strokeWidth = 5);
        canvas.drawCircle(const Offset(36, -14), 7,
            Paint()..color = const Color(0xFF5D4037).withValues(alpha: opacity));
      } else {
        canvas.drawLine(const Offset(22, 4), const Offset(34, -12), wpnP);
      }
    }

    // Head
    _p.style = PaintingStyle.fill;
    _p.color = (e.type == EnemyType.troll ? const Color(0xFF7B1FA2) : const Color(0xFFA1887F))
        .withValues(alpha: opacity);
    canvas.drawCircle(Offset(0, -18), e.type == EnemyType.troll ? 14 : 10, _p);

    if (e.type == EnemyType.soldier || e.type == EnemyType.armored) {
      _p.color = const Color(0xFF616161).withValues(alpha: opacity);
      canvas.drawOval(Rect.fromCenter(center: const Offset(0, -22), width: 22, height: 14), _p);
      _p.color = const Color(0xFF424242).withValues(alpha: opacity);
      canvas.drawRect(Rect.fromLTWH(-3, -19, 6, 8), _p);
    }
    if (e.type == EnemyType.troll) {
      _p.color = const Color(0xFF4A148C).withValues(alpha: opacity);
      canvas.drawOval(Rect.fromCenter(center: const Offset(-8, -30), width: 6, height: 14), _p);
      canvas.drawOval(Rect.fromCenter(center: const Offset( 8, -30), width: 6, height: 14), _p);
    }

  }

  void _drawFireballs(Canvas canvas) {
    for (final f in fireballs) {
      final opacity = f.dying ? (1 - f.dyingT).clamp(0.0, 1.0) : 1.0;
      canvas.save();
      canvas.translate(f.x, f.y);
      canvas.rotate(f.rot);

      _p
        ..color = const Color(0xFFFF6D00).withValues(alpha: 0.25 * opacity)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset.zero, 22, _p);

      for (final layer in [
        [22.0, const Color(0xFFFF3D00)],
        [17.0, const Color(0xFFFF6D00)],
        [12.0, const Color(0xFFFFAB40)],
        [ 7.0, const Color(0xFFFFFF8D)],
      ]) {
        _p.color = (layer[1] as Color).withValues(alpha: opacity);
        canvas.drawCircle(Offset.zero, layer[0] as double, _p);
      }

      if (f.letter.isEmpty) {
        canvas.restore();
        continue;
      }

      // Counter-rotate canvas so the letter always reads upright
      canvas.rotate(-f.rot);

      // High-contrast dark pill behind the letter
      _p
        ..color = Colors.black.withValues(alpha: 0.82 * opacity)
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset.zero, 15, _p);
      // Thin orange ring for flavour
      _p
        ..color = const Color(0xFFFF6D00).withValues(alpha: 0.55 * opacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawCircle(Offset.zero, 15, _p);
      _p.style = PaintingStyle.fill;

      final ltp = TextPainter(
        text: TextSpan(
          text: f.letter.toUpperCase(),
          style: TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.bold,
            color: Colors.white.withValues(alpha: opacity),
            shadows: const [
              Shadow(blurRadius: 1, color: Colors.black),
              Shadow(blurRadius: 6, color: Color(0xFFFFAB40)),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      ltp.paint(canvas, Offset(-ltp.width / 2, -ltp.height / 2));
      canvas.restore();
    }
  }

  // ── Dragon ─────────────────────────────────────────────────────────────────
  void _drawDragon(Canvas canvas, Size size) {
    final isBoss = dragon.phase == GamePhase.bossFight ||
                   dragon.phase == GamePhase.bossEntry;
    final scale  = isBoss ? 1.6 : 0.85;

    canvas.save();
    canvas.translate(dragon.x, dragon.y);
    canvas.scale(scale);

    _p
      ..color = const Color(0xFFD32F2F).withValues(alpha: isBoss ? 0.25 : 0.1)
      ..style = PaintingStyle.fill;
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 90, height: 50), _p);

    _drawDragonWing(canvas, dragon.wingT, left: true);
    _drawDragonWing(canvas, dragon.wingT, left: false);

    // Tail
    final tailP = Paint()
      ..color = const Color(0xFF7B1FA2)
      ..style = PaintingStyle.stroke ..strokeWidth = 8 ..strokeCap = StrokeCap.round;
    final tail = Path()..moveTo(30, 10)..quadraticBezierTo(60, 30, 80, 10)
                       ..quadraticBezierTo(100, -5, 90, 20);
    canvas.drawPath(tail, tailP);
    _p.color = const Color(0xFF4A148C);
    for (double t = 0.3; t <= 0.8; t += 0.25) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(30 + t * 60, 10 + sin(t * pi) * 20), width: 6, height: 10),
        _p,
      );
    }

    // Body
    _p.color = const Color(0xFF7B1FA2);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 70, height: 40), _p);
    _p.color = const Color(0xFF9C4DCC);
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 6), width: 44, height: 26), _p);
    _p.color = const Color(0xFF4A148C);
    for (int i = -2; i <= 2; i++) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(i * 14.0, -20.0 - (i == 0 ? 6 : 0)), width: 7, height: 14),
        _p,
      );
    }

    // Neck + head
    _p.color = const Color(0xFF7B1FA2);
    canvas.drawOval(Rect.fromCenter(center: const Offset(-30, -15), width: 22, height: 30), _p);
    _p.color = const Color(0xFF6A1B9A);
    canvas.drawOval(Rect.fromCenter(center: const Offset(-50, -22), width: 38, height: 26), _p);
    _p.color = const Color(0xFF7B1FA2);
    canvas.drawOval(Rect.fromCenter(center: const Offset(-66, -20), width: 22, height: 16), _p);

    // Nostril glow
    _p.color = const Color(0xFFFF1744).withValues(alpha: 0.7);
    canvas.drawCircle(const Offset(-72, -18), 4, _p);
    canvas.drawCircle(const Offset(-64, -16), 3, _p);

    // Eye
    _p.color = const Color(0xFFFFD600);
    canvas.drawCircle(const Offset(-44, -26), 6, _p);
    _p.color = Colors.black;
    canvas.drawCircle(const Offset(-42, -26), 3, _p);
    _p.color = Colors.white;
    canvas.drawCircle(const Offset(-41, -27), 1.5, _p);

    // Horns
    _p.color = const Color(0xFF4A148C);
    for (final hx in [-44.0, -36.0]) {
      canvas.drawOval(Rect.fromCenter(center: Offset(hx, -34), width: 7, height: 14), _p);
    }

    // Fire breath
    if (dragon.breathing && isBoss) {
      for (int i = 0; i < 4; i++) {
        final len    = 40.0 + i * 20;
        final spread = i * 8.0;
        _p.color = [
          const Color(0xFFFF1744),
          const Color(0xFFFF6D00),
          const Color(0xFFFFAB40),
          const Color(0xFFFFFF8D),
        ][i].withValues(alpha: 0.7 - i * 0.15);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(-78 - len * 0.5, -18 + spread * 0.2),
            width: len, height: 12 + spread,
          ),
          _p,
        );
      }
    }

    // Boss HP bar
    if (isBoss) {
      const barW = 90.0;
      _p.color = Colors.black.withValues(alpha: 0.6);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(0, 40), width: barW, height: 8),
          const Radius.circular(4),
        ),
        _p,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-barW / 2, 36, barW * dragon.hp / 100, 8),
          const Radius.circular(4),
        ),
        Paint()..color = const Color(0xFFEF5350)
               ..shader = const LinearGradient(
                  colors: [Color(0xFFEF5350), Color(0xFFFF8F00)],
               ).createShader(Rect.fromLTWH(-barW / 2, 36, barW, 8)),
      );
    }

    canvas.restore();
  }

  void _drawDragonWing(Canvas canvas, double wt, {required bool left}) {
    final sign  = left ? -1.0 : 1.0;
    final angle = sign * (0.3 + sin(wt) * 0.5);
    canvas.save();
    canvas.rotate(angle);
    final wingP = Paint()..color = const Color(0xFF4A148C).withValues(alpha: 0.85);
    final memP  = Paint()
      ..color = const Color(0xFF6A1B9A).withValues(alpha: 0.55)
      ..style  = PaintingStyle.stroke ..strokeWidth = 1.5;
    final path = Path()
      ..moveTo(0, -10)
      ..lineTo(sign * 70, -60 + sin(wt) * 20)
      ..lineTo(sign * 90, -30 + sin(wt) * 15)
      ..lineTo(sign * 60,  10)
      ..lineTo(sign * 30,  20)
      ..close();
    canvas.drawPath(path, wingP);
    for (double t = 0.2; t < 0.9; t += 0.25) {
      canvas.drawLine(
        Offset(sign * t * 30, 0),
        Offset(sign * t * 90, -60 + sin(wt) * 20 + t * 30),
        memP,
      );
    }
    canvas.restore();
  }

  // ── Knight ──────────────────────────────────────────────────────────────────
  void _drawKnight(Canvas canvas) {
    final x = knight.x;
    final y = knight.y;
    final st = knight.slashT;
    final it = knight.idleT;
    final isSlashing = st > 0;
    final dir = knight.slashDir;
    final idle = sin(it) * 2.5;

    canvas.save();
    canvas.translate(x, y + idle);

    // Shadow
    _p
      ..color = Colors.black.withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, 6), width: 40, height: 12), _p);

    // Cape
    final capeP = Paint()
      ..color = const Color(0xFFB71C1C)
      ..strokeWidth = 10 ..strokeCap = StrokeCap.round ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()..moveTo(-10, -30)..quadraticBezierTo(-22, 0, -18 + sin(it * 0.8) * 6, 22),
      capeP,
    );

    // Legs
    final legP = Paint()
      ..color = const Color(0xFF263238)
      ..strokeWidth = 7 ..strokeCap = StrokeCap.round ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(-6, 8), const Offset(-10, 28), legP);
    canvas.drawLine(const Offset( 6, 8), const Offset( 10, 28), legP);
    final bootP = Paint()..color = const Color(0xFF37474F);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(-13, 24, 12, 7), const Radius.circular(3)), bootP);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(  5, 24, 12, 7), const Radius.circular(3)), bootP);

    // Body armor
    final armorP = Paint()..color = const Color(0xFF546E7A);
    canvas.drawPath(
      Path()..moveTo(-13, -12)..lineTo(-12, 10)..lineTo(12, 10)..lineTo(13, -12)..close(),
      armorP,
    );
    final lineP = Paint()..strokeWidth = 1.5 ..style = PaintingStyle.stroke;
    lineP.color = const Color(0xFF37474F);
    canvas.drawLine(const Offset(-12, -4), const Offset(12, -4), lineP);
    lineP.strokeWidth = 1;
    canvas.drawLine(const Offset(0, -12), const Offset(0, 10), lineP);
    _p.color = const Color(0xFFFFD700).withValues(alpha: 0.5);
    canvas.drawOval(Rect.fromCenter(center: const Offset(0, -2), width: 12, height: 10), _p);

    // Shield
    final shieldPath = Path()
      ..moveTo(-18, -16) ..lineTo(-28, -10) ..lineTo(-28, 6)
      ..quadraticBezierTo(-28, 14, -22, 18) ..lineTo(-18, 14) ..close();
    canvas.drawPath(shieldPath, Paint()..color = const Color(0xFF1565C0));
    canvas.drawPath(shieldPath, Paint()
      ..color = const Color(0xFF0D47A1)
      ..style = PaintingStyle.stroke ..strokeWidth = 1.5);
    final crossP = Paint()..color = const Color(0xFFFFD700) ..strokeWidth = 2 ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(-23, -4), const Offset(-23,  8), crossP);
    canvas.drawLine(const Offset(-27,  2), const Offset(-19,  2), crossP);

    // Arms & sword
    if (isSlashing) {
      double swingA;
      if (dir > 0) swingA = -pi * 0.6 + st * pi * 1.1;
      else         swingA = -pi * 0.9 + st * pi * 0.8;

      final armEnd = Offset(12 + cos(swingA) * 22, -4 + sin(swingA) * 22);
      canvas.drawLine(const Offset(10, -4), armEnd,
          Paint()..color = const Color(0xFF546E7A) ..strokeWidth = 7
            ..strokeCap = StrokeCap.round ..style = PaintingStyle.stroke);

      final swordEnd = Offset(armEnd.dx + cos(swingA) * 44, armEnd.dy + sin(swingA) * 44);
      canvas.drawLine(armEnd, swordEnd,
          Paint()..color = Colors.white.withValues(alpha: 0.4) ..strokeWidth = 9
            ..strokeCap = StrokeCap.round ..style = PaintingStyle.stroke);
      canvas.drawLine(armEnd, swordEnd,
          Paint()..color = const Color(0xFFECEFF1) ..strokeWidth = 3
            ..strokeCap = StrokeCap.round ..style = PaintingStyle.stroke);
      canvas.drawLine(const Offset(10, -4), armEnd,
          Paint()..color = const Color(0xFF8D6E63) ..strokeWidth = 5
            ..strokeCap = StrokeCap.round ..style = PaintingStyle.stroke);

      final cgAngle = swingA + pi / 2;
      canvas.drawLine(
        Offset(armEnd.dx + cos(cgAngle) * 8, armEnd.dy + sin(cgAngle) * 8),
        Offset(armEnd.dx - cos(cgAngle) * 8, armEnd.dy - sin(cgAngle) * 8),
        Paint()..color = const Color(0xFFFFD700) ..strokeWidth = 3 ..style = PaintingStyle.stroke,
      );
      if (st > 0.3) {
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(12 + cos(swingA) * 11, -4 + sin(swingA) * 11),
            width: 60, height: 60,
          ),
          swingA - 0.4, 0.8 * (1 - st), false,
          Paint()..color = Colors.white.withValues(alpha: 0.35 * st) ..strokeWidth = 2
            ..style = PaintingStyle.stroke,
        );
      }
    } else {
      canvas.drawLine(const Offset(10, -4), const Offset(24, 10),
          Paint()..color = const Color(0xFF546E7A) ..strokeWidth = 7
            ..strokeCap = StrokeCap.round ..style = PaintingStyle.stroke);
      canvas.drawLine(const Offset(22, 8), const Offset(30, -8),
          Paint()..color = const Color(0xFFECEFF1) ..strokeWidth = 3
            ..strokeCap = StrokeCap.round ..style = PaintingStyle.stroke);
    }

    // Helmet
    canvas.drawRect(Rect.fromLTWH(-5, -22, 10, 10), Paint()..color = const Color(0xFF78909C));
    final helmPath = Path()
      ..moveTo(-12, -22) ..lineTo(-14, -36)
      ..quadraticBezierTo(-10, -46, 0, -48)
      ..quadraticBezierTo(10, -46, 14, -36)
      ..lineTo(12, -22) ..close();
    canvas.drawPath(helmPath, Paint()..color = const Color(0xFF455A64));
    canvas.drawPath(helmPath, Paint()
      ..color = const Color(0xFF37474F)
      ..style = PaintingStyle.stroke ..strokeWidth = 1.5);
    canvas.drawRect(Rect.fromLTWH(-8, -34, 16, 5), Paint()..color = const Color(0xFF263238));
    canvas.drawRect(Rect.fromLTWH(-6, -33, 12, 3),
        Paint()..color = const Color(0xFF64FFDA).withValues(alpha: 0.6));
    canvas.drawRect(Rect.fromLTWH(-2, -52, 4, 14), Paint()..color = const Color(0xFFB71C1C));
    canvas.drawOval(Rect.fromLTWH(-4, -56, 8, 8),  Paint()..color = const Color(0xFFB71C1C));

    canvas.restore();
  }

  @override
  bool shouldRepaint(BattlePainter o) => true;
}
