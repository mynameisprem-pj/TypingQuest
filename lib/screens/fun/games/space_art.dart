import 'package:flutter/material.dart';

class AlienPainter extends CustomPainter {
  final Color color;
  final bool targeted, dying;
  AlienPainter(this.color, this.targeted, this.dying);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = dying ? color.withValues(alpha: 0.3) : color;
    final glow = Paint()
      ..color = color.withValues(alpha: targeted ? 0.4 : 0.15);

    final cx = size.width / 2;
    final cy = size.height / 2;

    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(cx, cy), width: size.width * 0.9, height: size.height * 0.7),
      glow,
    );

    final body = Paint()
      ..color = color.withValues(alpha: dying ? 0.2 : 0.85)
      ..style = PaintingStyle.fill;
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(cx, cy + 4),
          width: size.width * 0.85,
          height: size.height * 0.55),
      body,
    );

    final dome = Paint()
      ..color = color.withValues(alpha: dying ? 0.1 : 0.5)
      ..style = PaintingStyle.fill;
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(cx, cy - 2),
          width: size.width * 0.42,
          height: size.height * 0.55),
      dome,
    );

    if (!dying) {
      final light = Paint()..color = Colors.white.withValues(alpha: 0.9);
      for (int i = 0; i < 5; i++) {
        canvas.drawCircle(Offset(cx - 16 + i * 8.0, cy + 6), 2, light);
      }
    }

    p.style = PaintingStyle.stroke;
    p.strokeWidth = 1.5;
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(cx, cy + 4),
          width: size.width * 0.85,
          height: size.height * 0.55),
      p,
    );
  }

  @override
  bool shouldRepaint(AlienPainter old) =>
      old.targeted != targeted || old.dying != dying;
}

class BossPainter extends CustomPainter {
  final Color color;
  final double pulse;
  final bool dying;
  BossPainter(this.color, this.pulse, this.dying);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    final glow = Paint()
      ..color = color.withValues(alpha: 0.15 + pulse * 0.1);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, cy), width: size.width, height: size.height),
      glow,
    );

    final body = Paint()..color = color.withValues(alpha: dying ? 0.2 : 0.8);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(cx, cy + 6),
          width: size.width * 0.9,
          height: size.height * 0.65),
      body,
    );

    final wing = Paint()..color = color.withValues(alpha: dying ? 0.15 : 0.5);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(cx - size.width * 0.35, cy + 4),
          width: size.width * 0.3,
          height: size.height * 0.35),
      wing,
    );
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(cx + size.width * 0.35, cy + 4),
          width: size.width * 0.3,
          height: size.height * 0.35),
      wing,
    );

    final dome = Paint()..color = color.withValues(alpha: dying ? 0.1 : 0.4);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(cx, cy - 4),
          width: size.width * 0.38,
          height: size.height * 0.6),
      dome,
    );

    if (!dying) {
      final light = Paint()
        ..color = Colors.white.withValues(alpha: 0.7 + pulse * 0.3);
      for (int i = 0; i < 7; i++) {
        canvas.drawCircle(Offset(cx - 24 + i * 8.0, cy + 8), 3, light);
      }
    }

    final outline = Paint()
      ..color = color.withValues(alpha: 0.8 + pulse * 0.2)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(cx, cy + 6),
          width: size.width * 0.9,
          height: size.height * 0.65),
      outline,
    );
  }

  @override
  bool shouldRepaint(BossPainter old) =>
      old.pulse != pulse || old.dying != dying;
}

class ShipPainter extends CustomPainter {
  final double engineFlicker;
  final bool hit;
  final double tiltAngle;
  ShipPainter(this.engineFlicker, this.hit, this.tiltAngle);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;

    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(tiltAngle);
    canvas.translate(-cx, -cy);

    final flame = Paint()
      ..color = Color.lerp(const Color(0xFFFF8800), const Color(0xFFFFFF00),
              engineFlicker)!
          .withValues(alpha: 0.8 + engineFlicker * 0.2);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(cx, size.height - 8),
          width: 16,
          height: 20 + engineFlicker * 10),
      flame,
    );

    final bodyColor = hit ? const Color(0xFFFF4444) : const Color(0xFF4FC3F7);
    final body = Paint()..color = bodyColor;
    final bodyPath = Path()
      ..moveTo(cx, 0)
      ..lineTo(cx + 18, size.height - 20)
      ..lineTo(cx + 10, size.height - 10)
      ..lineTo(cx - 10, size.height - 10)
      ..lineTo(cx - 18, size.height - 20)
      ..close();
    canvas.drawPath(bodyPath, body);

    final wing = Paint()..color = const Color(0xFF0288D1);
    final lWing = Path()
      ..moveTo(cx - 14, size.height - 28)
      ..lineTo(cx - 28, size.height - 14)
      ..lineTo(cx - 12, size.height - 14)
      ..close();
    final rWing = Path()
      ..moveTo(cx + 14, size.height - 28)
      ..lineTo(cx + 28, size.height - 14)
      ..lineTo(cx + 12, size.height - 14)
      ..close();
    canvas.drawPath(lWing, wing);
    canvas.drawPath(rWing, wing);

    final cockpit = Paint()
      ..color = const Color(0xFFB3E5FC).withValues(alpha: 0.9);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(cx, size.height * 0.38), width: 14, height: 18),
      cockpit,
    );

    final glow = Paint()
      ..color = bodyColor.withValues(alpha: 0.3);
    canvas.drawPath(bodyPath, glow);

    canvas.restore();
  }

  @override
  bool shouldRepaint(ShipPainter old) =>
      old.engineFlicker != engineFlicker ||
      old.hit != hit ||
      old.tiltAngle != tiltAngle;
}
