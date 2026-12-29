// ignore_for_file: library_private_types_in_public_api
import 'dart:math';
import 'package:flutter/material.dart';
import '../arcade/arcade_game.dart';

enum _Kind { treasure, air, shark }

class _Item extends WordTarget {
  _Item(super.word, super.x, super.y, this.kind, this.speed, this.phase,
      {this.value = 0});
  final _Kind kind;
  final double speed, phase;
  final int value;

  /// Sharks face the way they swim.
  bool left = false;
}

/// Collect treasure on the way down, keep the air topped up, drive off sharks.
class DeepSeaDiver extends ArcadeGame with TargetTyping<_Item> {
  DeepSeaDiver(super.level) {
    lives = 3;
  }

  static const _treasure = [
    ['gold', 'coin', 'gem', 'ring', 'pearl', 'shell', 'jade', 'urn', 'opal',
     'idol', 'vase', 'map', 'key', 'crown', 'ruby', 'bell'],
    ['silver', 'amber', 'topaz', 'anchor', 'goblet', 'locket', 'medal',
     'chest', 'emerald', 'bronze', 'dagger', 'relic', 'crystal', 'quartz',
     'helmet', 'ivory', 'necklace', 'pendant', 'jewel', 'statue'],
    ['sapphire', 'amethyst', 'bracelet', 'doubloon', 'shipwreck', 'figurehead',
     'moonstone', 'turquoise', 'chandelier', 'inscription', 'gemstone',
     'platinum', 'heirloom', 'kingdom', 'obsidian', 'lapis lazuli'],
  ];
  static const _sharks = [
    ['fin', 'jaw', 'bite', 'dart', 'lurk', 'hunt', 'prowl', 'snap', 'wild'],
    ['teeth', 'attack', 'circle', 'hunter', 'danger', 'lurking', 'shadow',
     'vicious', 'rapid'],
    ['predator', 'hammerhead', 'relentless', 'ferocious', 'menacing',
     'territorial', 'aggressive', 'bloodhound', 'silhouette'],
  ];
  static const _airWords = ['air', 'oxygen', 'breathe'];

  static const _drain = [2.4, 3.0, 3.6]; // percent per second
  static const _rise = [34.0, 46.0, 58.0];
  static const _sharkSeconds = [9.0, 7.5, 7.0];

  late final _loot = Every(const [2.4, 2.0, 1.7][level], first: .3);
  late final _attack = Every(const [11.0, 8.5, 6.5][level], first: 10);
  late final _tank = Every(const [13.0, 13.0, 13.0][level], first: 8);
  final List<List<double>> _bubbles = [];
  double _air = 100, _depth = 0, _hurt = 0;
  int _found = 0;

  Offset get _diver => Offset(w / 2 + sin(time * .7) * 12, h * .4);

  @override
  String get outcome =>
      _air <= 0 ? 'You ran out of air' : 'The sharks got too close';
  @override
  List<HudItem> get hud => [
        HudItem('air', '${_air.ceil()}%'),
        HudItem('depth', '${_depth ~/ 5 * 5} m'),
        HudItem('treasure', '$_found'),
      ];
  @override
  List<HudItem> get summary => [
        HudItem('depth', '${_depth.round()} m'),
        HudItem('treasure', '$_found'),
      ];

  @override
  double urgency(_Item t) => t.kind == _Kind.shark ? 1e6 : -t.y;

  Iterable<String> get _words => live.map((t) => t.word);

  @override
  void update(double dt) {
    final pace = 1 + min(.8, time / 150);
    _depth += dt * 2.2 * pace;
    _hurt = max(0, _hurt - dt);
    _air = max(0, _air - _drain[level] * (1 + time / 300) * dt);
    if (_air <= 0) {
      over = true;
      return;
    }

    if (_loot.tick(dt) && live.length < 7) {
      final word = pickWord(_treasure[level], _words);
      if (_isFree(word)) {
        targets.add(_Item(word, _lane(), h + 30, _Kind.treasure,
            _rise[level] * pace * speedY, between(0, 6),
            value: word.length * 12));
      }
    }
    if (_tank.tick(dt)) {
      final word = _airWords[level];
      if (_isFree(word)) {
        targets.add(_Item(word, _lane(), h + 30, _Kind.air,
            _rise[level] * pace * speedY, between(0, 6)));
      } else {
        _tank.interval = 13;
      }
    }
    if (_attack.tick(dt)) {
      final word = pickWord(_sharks[level], _words);
      final fromLeft = rng.nextBool();
      final x = fromLeft ? -60.0 : w + 60;
      final distance = w / 2 + 60;
      if (_isFree(word)) {
        targets.add(_Item(word, x, _diver.dy + between(-50, 70), _Kind.shark,
            distance / _sharkSeconds[level] * min(1.4, pace), 0)
          ..left = !fromLeft);
      }
    }

    for (final t in targets) {
      if (t.done) {
        t.gone += dt;
        switch (t.kind) {
          case _Kind.shark:
            t.x += (t.left ? 1 : -1) * 420 * dt;
          default:
            t.x += (_diver.dx - t.x) * min(1, dt * 9);
            t.y += (_diver.dy - t.y) * min(1, dt * 9);
        }
        continue;
      }
      if (t.kind == _Kind.shark) {
        final d = _diver - Offset(t.x, t.y);
        if (d.distance < 46) {
          retire(t);
          _hurt = .6;
          effects.burst(_diver.dx, _diver.dy, const Color(0xFFFF6B6B));
          loseLife();
        } else {
          t.x += d.dx / d.distance * t.speed * dt;
          t.y += d.dy / d.distance * t.speed * dt;
        }
      } else {
        t.y -= t.speed * dt;
        if (t.y < 14) {
          retire(t);
          t.gone = 9;
        }
      }
    }
    targets.removeWhere((t) => t.gone > (t.kind == _Kind.shark ? 1.4 : .45));

    if (rng.nextDouble() < dt * 5) {
      _bubbles.add([_diver.dx + 14, _diver.dy - 18, between(2, 5)]);
    }
    for (final b in _bubbles) {
      b[1] -= 70 * dt;
      b[0] += sin(b[1] * .06) * 14 * dt;
    }
    _bubbles.removeWhere((b) => b[1] < 0);
  }

  bool _isFree(String word) => !_words.any((o) => o[0] == word[0]);

  /// Left or right of the diver, away from recent arrivals.
  double _lane() {
    final spots = [for (final f in const [.16, .36, .64, .84]) w * f]..shuffle(rng);
    double room(double x) => live.isEmpty
        ? 0
        : live.map((t) => (t.x - x).abs() + (h - t.y).abs()).reduce(min);
    return spots.reduce((a, b) => room(a) >= room(b) ? a : b);
  }

  @override
  void onComplete(_Item t) {
    final before = score;
    switch (t.kind) {
      case _Kind.treasure:
        _found++;
        wordDone(t.value);
        effects.burst(t.x, t.y, const Color(0xFFFFD43B));
      case _Kind.air:
        _air = min(100, _air + 45);
        wordDone(20);
        effects.burst(t.x, t.y, const Color(0xFF99E9F2));
      case _Kind.shark:
        wordDone(t.word.length * 15);
        effects.burst(t.x, t.y, Colors.white);
    }
    effects.label(
        t.x,
        t.y - 34,
        t.kind == _Kind.air ? 'Air +45%' : '+${score - before}',
        t.kind == _Kind.air ? const Color(0xFF99E9F2) : const Color(0xFFFFE066));
  }

  @override
  void paint(Canvas canvas) {
    // The water darkens in steps so the backdrop is rarely redrawn.
    final dark = min(8, _depth ~/ 25);
    scenery.paint(canvas, (size, dark), (c) {
      final t = dark / 8;
      c.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(const Color(0xFF1C7EA6), const Color(0xFF0B2F4F), t)!,
                Color.lerp(const Color(0xFF0B3C5D), const Color(0xFF041220), t)!,
              ],
            ).createShader(Offset.zero & size));
      if (t < 1) {
        final ray = Paint()
          ..color = Colors.white.withValues(alpha: .05 * (1 - t));
        for (var i = 0; i < 4; i++) {
          final x = w * (.1 + i * .26);
          c.drawPath(
              Path()
                ..moveTo(x, 0)
                ..lineTo(x + 46, 0)
                ..lineTo(x - 40, h)
                ..lineTo(x - 160, h)
                ..close(),
              ray);
        }
      }
    });
    // Rock walls slide up as the diver goes down.
    final rock = Paint()..color = const Color(0xFF06223A);
    final slide = _depth * 9 % 120;
    for (var y = -slide - 60; y < h + 60; y += 120) {
      for (final (x, r) in [(-14.0, 38.0), (w + 14, 44.0)]) {
        canvas.drawCircle(Offset(x, y + r), r, rock);
        canvas.drawCircle(Offset(x, y + r + 58), r * .7, rock);
      }
    }
    for (final b in _bubbles) {
      canvas.drawCircle(
          Offset(b[0], b[1]),
          b[2],
          Paint()
            ..style = PaintingStyle.stroke
            ..color = Colors.white.withValues(alpha: .5));
    }
    for (final t in targets) {
      if (t.kind != _Kind.shark) _drawFind(canvas, t);
    }
    _drawDiver(canvas);
    for (final t in targets) {
      if (t.kind == _Kind.shark) _drawShark(canvas, t);
    }
    _drawAir(canvas);
    for (final t in live) {
      if (t != locked) _label(canvas, t);
    }
    if (locked != null) _label(canvas, locked!);
  }

  void _label(Canvas canvas, _Item t) =>
      drawWord(canvas, t.word, t.typed, Offset(t.x, t.y + 34),
          accent: switch (t.kind) {
            _Kind.treasure => const Color(0xFFFFD43B),
            _Kind.air => const Color(0xFF66D9E8),
            _Kind.shark => const Color(0xFFFF6B6B),
          },
          active: t == locked);

  void _drawFind(Canvas canvas, _Item t) {
    canvas.save();
    canvas.translate(t.x + sin(time + t.phase) * 3, t.y);
    if (t.done) canvas.scale(max(.05, 1 - t.gone * 2));
    if (t.kind == _Kind.air) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: 20, height: 34),
              const Radius.circular(9)),
          Paint()..color = const Color(0xFF3BC9DB));
      canvas.drawRect(const Rect.fromLTWH(-3, -23, 6, 7),
          Paint()..color = const Color(0xFFCED4DA));
      canvas.drawRect(const Rect.fromLTWH(-10, -4, 20, 5),
          Paint()..color = Colors.white);
    } else {
      final wood = Paint()..color = const Color(0xFF8D5A2B);
      canvas.drawRect(const Rect.fromLTWH(-19, -4, 38, 18), wood);
      canvas.drawRRect(
          RRect.fromRectAndCorners(const Rect.fromLTWH(-19, -16, 38, 12),
              topLeft: const Radius.circular(9),
              topRight: const Radius.circular(9)),
          wood..color = const Color(0xFFA66A33));
      final gold = Paint()..color = const Color(0xFFFFD43B);
      canvas.drawRect(const Rect.fromLTWH(-19, -5, 38, 3), gold);
      canvas.drawRect(const Rect.fromLTWH(-13, -16, 3, 30), gold);
      canvas.drawRect(const Rect.fromLTWH(10, -16, 3, 30), gold);
      canvas.drawRect(const Rect.fromLTWH(-4, -6, 8, 8), gold);
    }
    canvas.restore();
  }

  void _drawShark(Canvas canvas, _Item t) {
    canvas.save();
    canvas.translate(t.x, t.y);
    // Drawn facing right; a retreating shark turns round.
    final facesLeft = t.done && t.gone < 1.4 ? !t.left : t.left;
    if (facesLeft) canvas.scale(-1, 1);
    final tail = sin(time * 9) * 6;
    final p = Paint()..color = const Color(0xFF8FA3B5);
    canvas.drawPath(
        Path()
          ..moveTo(46, 0)
          ..quadraticBezierTo(18, -22, -30, -4)
          ..lineTo(-50, -18 + tail)
          ..lineTo(-44, tail * .4)
          ..lineTo(-52, 14 + tail)
          ..lineTo(-30, 4)
          ..quadraticBezierTo(10, 20, 46, 0)
          ..close(),
        p);
    canvas.drawPath(
        Path()
          ..moveTo(-4, -13)
          ..lineTo(-12, -32)
          ..lineTo(14, -13)
          ..close(),
        p);
    canvas.drawPath(
        Path()
          ..moveTo(40, 3)
          ..quadraticBezierTo(8, 18, -28, 4)
          ..quadraticBezierTo(8, 8, 40, 3)
          ..close(),
        Paint()..color = const Color(0xFFDEE6EC));
    canvas.drawCircle(
        const Offset(30, -5), 2.4, Paint()..color = const Color(0xFF11141C));
    canvas.restore();
  }

  void _drawDiver(Canvas canvas) {
    canvas.save();
    canvas.translate(_diver.dx, _diver.dy);
    if (_hurt > 0) canvas.translate(sin(time * 70) * 4, 0);
    // Head down, swimming.
    final suit = Paint()
      ..color = _hurt > 0 ? const Color(0xFFFF6B6B) : const Color(0xFFF08C00)
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    final kick = sin(time * 6) * 7;
    canvas.drawLine(const Offset(-5, -10), Offset(-9 + kick, -36), suit);
    canvas.drawLine(const Offset(5, -10), Offset(9 - kick, -36), suit);
    final fin = Paint()..color = const Color(0xFF22B8CF);
    for (final x in [-9 + kick, 9 - kick]) {
      canvas.drawPath(
          Path()
            ..moveTo(x - 4, -38)
            ..lineTo(x + 4, -38)
            ..lineTo(x + 9, -56)
            ..lineTo(x - 9, -56)
            ..close(),
          fin);
    }
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 24, height: 34),
            const Radius.circular(10)),
        suit);
    suit.strokeWidth = 7;
    canvas.drawLine(const Offset(-11, 6), Offset(-24, 18 + kick * .4), suit);
    canvas.drawLine(const Offset(11, 6), Offset(24, 18 - kick * .4), suit);
    canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-6, -16, 12, 26),
            const Radius.circular(6)),
        Paint()..color = const Color(0xFFCED4DA));
    canvas.drawCircle(
        const Offset(0, 24), 11, Paint()..color = const Color(0xFFFFD8A8));
    canvas.drawRRect(
        RRect.fromRectAndRadius(const Rect.fromLTWH(-9, 21, 18, 9),
            const Radius.circular(4)),
        Paint()..color = const Color(0xFF1864AB));
    canvas.restore();
  }

  void _drawAir(Canvas canvas) {
    final low = _air < 25;
    final bar = Rect.fromLTWH(12, 12, min(180, w * .4), 8);
    canvas.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(4)),
        Paint()..color = Colors.black38);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(bar.left, bar.top, bar.width * _air / 100, 8),
            const Radius.circular(4)),
        Paint()
          ..color = low
              ? const Color(0xFFFF6B6B)
                  .withValues(alpha: .65 + .35 * sin(time * 8))
              : const Color(0xFF66D9E8));
  }
}
