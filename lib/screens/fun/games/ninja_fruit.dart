// ignore_for_file: library_private_types_in_public_api
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../data/word_bank.dart';
import '../arcade/arcade_game.dart';

enum _Kind {
  apple(Color(0xFFE03131), Color(0xFFFFF3BF)),
  orange(Color(0xFFF76707), Color(0xFFFFC078)),
  lemon(Color(0xFFFCC419), Color(0xFFFFF3BF)),
  watermelon(Color(0xFF2F9E44), Color(0xFFFF6B6B)),
  plum(Color(0xFF7048E8), Color(0xFFE599F7)),
  kiwi(Color(0xFF8D6E4A), Color(0xFFA9E34B)),
  bomb(Color(0xFF343A46), Color(0xFFFF6B6B));

  const _Kind(this.skin, this.flesh);
  final Color skin, flesh;
}

class _Fruit extends WordTarget {
  _Fruit(super.word, super.x, super.y, this.kind, this.vx, this.vy, this.cut);
  final _Kind kind;
  double vx, vy;

  /// Angle of the slice.
  final double cut;
  double spin = 0;
  bool get bomb => kind == _Kind.bomb;
  @override
  bool get avoid => bomb;
}

/// Fruit is thrown up in arcs; its word must be typed before it drops.
class NinjaFruit extends ArcadeGame with TargetTyping<_Fruit> {
  NinjaFruit(super.level) {
    lives = 3;
  }

  static const _lengths = [(1, 3), (3, 4), (4, 6)];
  static const _airTime = [5.0, 4.4, 4.2];
  static const _pause = [2.6, 2.0, 1.6];
  static const _radius = 27.0;

  late final _bank = [
    for (final word in commonWords)
      if (word.length >= _lengths[level].$1 && word.length <= _lengths[level].$2)
        word,
    if (level == 0) ...'bcdefghjklmnopqrstuvwxyz'.split(''),
  ];
  double _next = .6;
  int _sliced = 0;

  @override
  String get outcome => 'Out of lives';
  @override
  List<HudItem> get hud => [HudItem('sliced', '$_sliced')];
  @override
  double urgency(_Fruit t) => t.vy + t.y;

  @override
  void update(double dt) {
    _next -= dt;
    if (_next <= 0) _throw();
    final gravity = _gravity;
    for (final f in targets) {
      f.vy += gravity * dt;
      f.x += f.vx * dt;
      f.y += f.vy * dt;
      f.spin += dt * f.vx * .02;
      if (f.done) {
        f.gone += dt;
      } else if (f.vy > 0 && f.y > h + _radius) {
        retire(f);
        f.gone = 9;
        if (!f.bomb) {
          effects.label(f.x, h - 30, 'Missed', const Color(0xFFFF8787));
          loseLife();
        }
      }
    }
    targets.removeWhere((f) => f.gone > 1.2);
  }

  // More throws and shorter breaks as time goes on; flight time stays the same
  // so every fruit can be reached.
  double get _gravity => 8 * (h * .72) / pow(_airTime[level], 2);

  void _throw() {
    final step = min(3, time ~/ 25);
    _next = max(1.0, _pause[level] - time * .008) + step * .35;
    final count = 1 + (step == 0 ? 0 : rng.nextInt(step + 1));
    for (var i = 0; i < count; i++) {
      _launch(_Kind.values[rng.nextInt(_Kind.bomb.index)]);
    }
    if (time > 15 && rng.nextDouble() < .28) _launch(_Kind.bomb);
  }

  void _launch(_Kind kind) {
    final word = pickWord(
        kind == _Kind.bomb ? 'bcdfghjkmpqrtvwxyz'.split('') : _bank,
        live.map((f) => f.word));
    // Every first letter is taken: skip rather than throw something ambiguous.
    if (live.any((f) => f.word[0] == word[0])) return;
    final from = between(w * .12, w * .88);
    final to = between(w * .15, w * .85);
    final air = _airTime[level] * between(.92, 1.05);
    targets.add(_Fruit(word, from, h + _radius, kind, (to - from) / air,
        -_gravity * air / 2, between(-.7, .7)));
  }

  @override
  void onLetter(_Fruit target) {
    if (!target.bomb) return;
    retire(target);
    target.gone = 9;
    effects.burst(target.x, target.y, const Color(0xFFFF922B), count: 40, speed: 340);
    announce('That was a bomb', seconds: 1);
    loseLife();
  }

  @override
  void onComplete(_Fruit t) {
    _sliced++;
    t.vy = min(t.vy, 0) * .4 - 40;
    final before = score;
    wordDone(t.word.length * 10 + 10);
    effects.burst(t.x, t.y, t.kind.flesh, count: 16);
    effects.label(t.x, t.y - 40, '+${score - before}', Colors.white);
  }

  @override
  void paint(Canvas canvas) {
    scenery.paint(canvas, size, (c) {
      c.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF17302B), Color(0xFF244A3E), Color(0xFF17302B)],
            ).createShader(Offset.zero & size));
      // Bamboo
      for (var x = 24.0; x < w; x += 92) {
        final lean = sin(x) * 10;
        final stem = Paint()
          ..color = const Color(0xFF3B6B55).withValues(alpha: .45)
          ..strokeWidth = 11 + sin(x * 2) * 3
          ..strokeCap = StrokeCap.round;
        for (var y = 0.0; y < h; y += 74) {
          c.drawLine(Offset(x + lean * y / h, y + 4),
              Offset(x + lean * (y + 66) / h, y + 66), stem);
        }
      }
    });
    for (final f in targets) {
      canvas.save();
      canvas.translate(f.x, f.y);
      if (f.done) {
        final gap = 6 + f.gone * 70;
        canvas.rotate(f.cut);
        for (final side in const [-1, 1]) {
          canvas.save();
          canvas.translate(0, side * gap / 2);
          canvas.rotate(side * f.gone * .9);
          canvas.clipRect(side < 0
              ? const Rect.fromLTRB(-40, -40, 40, 0)
              : const Rect.fromLTRB(-40, 0, 40, 40));
          _drawFruit(canvas, f.kind);
          canvas.drawOval(
              Rect.fromCenter(
                  center: Offset.zero, width: _radius * 1.9, height: 13),
              Paint()..color = f.kind.flesh);
          canvas.restore();
        }
        if (f.gone < .22) {
          canvas.drawLine(
              const Offset(-62, 0),
              const Offset(62, 0),
              Paint()
                ..color = Colors.white.withValues(alpha: 1 - f.gone / .22)
                ..strokeWidth = 4 * (1 - f.gone / .22) + .5
                ..strokeCap = StrokeCap.round);
        }
      } else {
        canvas.rotate(f.spin);
        _drawFruit(canvas, f.kind);
      }
      canvas.restore();
    }
    for (final f in live) {
      drawWord(canvas, f.word, f.typed, Offset(f.x, f.y),
          accent: f.bomb ? const Color(0xFFFF6B6B) : f.kind.flesh,
          active: f == locked,
          fontSize: 17);
    }
  }

  static void _drawFruit(Canvas canvas, _Kind kind) {
    const r = _radius;
    final p = Paint()..color = kind.skin;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3
      ..color = const Color(0xFF5C4326);
    switch (kind) {
      case _Kind.lemon:
        canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: r * 2.4, height: r * 1.8),
            p);
      case _Kind.kiwi:
        canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: r * 2.2, height: r * 1.9),
            p);
      default:
        canvas.drawCircle(Offset.zero, r, p);
    }
    switch (kind) {
      case _Kind.watermelon:
        line
          ..color = const Color(0xFF1B6B2C)
          ..strokeWidth = 4;
        for (final bend in const [-.8, 0.0, .8]) {
          canvas.drawPath(
              Path()
                ..moveTo(bend * r * .6, -r * .9)
                ..quadraticBezierTo(bend * r * 1.2, 0, bend * r * .6, r * .9),
              line);
        }
      case _Kind.bomb:
        canvas.drawRect(
            Rect.fromCenter(
                center: const Offset(0, -r), width: 12, height: 9),
            p);
        canvas.drawPath(
            Path()
              ..moveTo(0, -r - 4)
              ..quadraticBezierTo(6, -r - 16, 16, -r - 12),
            line);
        canvas.drawCircle(
            const Offset(17, -r - 12), 5, Paint()..color = const Color(0xFFFFA94D));
      case _Kind.apple || _Kind.plum || _Kind.orange:
        canvas.drawLine(const Offset(0, -r + 3), const Offset(3, -r - 8), line);
        canvas.save();
        canvas.translate(9, -r - 4);
        canvas.rotate(-.4);
        canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: 15, height: 7),
            Paint()..color = const Color(0xFF51A351));
        canvas.restore();
      default:
    }
    canvas.drawOval(
        Rect.fromCenter(
            center: const Offset(-r * .4, -r * .45), width: 13, height: 8),
        Paint()..color = Colors.white.withValues(alpha: .35));
  }
}
