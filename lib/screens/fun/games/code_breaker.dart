import 'dart:math';
import 'package:flutter/material.dart';
import '../arcade/arcade_game.dart';

/// Type each code exactly, capitals and symbols included, before the alarm.
class CodeBreaker extends ArcadeGame {
  CodeBreaker(super.level) {
    lives = 3;
  }

  // Characters that look alike (0/O, 1/l/I) are left out.
  static const _lower = 'abcdefghijkmnpqrstuvwxyz';
  static const _upper = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  static const _digits = '23456789';
  static const _symbols = '!@#\$%&*-+=?/';
  static const _length = [4, 6, 8];
  static const _perChar = [2.2, 1.6, 1.25];
  static const _penalty = 1.5;

  String _code = '';
  int _typed = 0, _opened = 0;
  double _left = 1, _total = 1;
  double _openFor = 0, _dial = 0, _shake = 0;

  @override
  String get outcome => 'The alarm went off';
  @override
  String? get nextChar =>
      _openFor > 0 || _typed >= _code.length ? null : _code[_typed];
  @override
  List<HudItem> get hud => [HudItem('locks opened', '$_opened')];
  @override
  List<HudItem> get summary => [HudItem('locks opened', '$_opened')];

  @override
  void start() => _newCode();

  void _newCode() {
    final n = min(12, _length[level] + _opened ~/ 5);
    final chars = <String>[
      if (level >= 1) pick(_upper.split('')),
      pick(_digits.split('')),
      if (level >= 1) pick(_symbols.split('')),
    ];
    final all = [
      _lower,
      _digits,
      if (level >= 1) _upper,
      if (level >= 2) _symbols,
    ];
    while (chars.length < n) {
      chars.add(pick(pick(all).split('')));
    }
    _code = (chars..shuffle(rng)).join();
    _typed = 0;
    _total = 1.2 + n * max(_perChar[level] * .2, _perChar[level] - _opened * .02);
    _left = _total;
  }

  @override
  void update(double dt) {
    _shake = max(0, _shake - dt);
    final turn = _typed * 2.4 * (_typed.isEven ? 1 : -1);
    _dial += (turn - _dial) * min(1, dt * 9);
    if (_openFor > 0) {
      _openFor -= dt;
      if (_openFor <= 0) _newCode();
      return;
    }
    _left -= dt;
    if (_left <= 0) {
      _shake = .5;
      loseLife();
      if (!over) {
        announce('Time is up. New code');
        _newCode();
      }
    }
  }

  @override
  void onChar(String char) {
    if (_openFor > 0 || _typed >= _code.length) return;
    if (char != _code[_typed]) {
      _shake = .3;
      _left -= _penalty;
      effects.label(w / 2, h * .12, '-${_penalty}s', const Color(0xFFFF8787));
      miss();
      return;
    }
    _typed++;
    hit();
    if (_typed < _code.length) return;
    _opened++;
    final before = score;
    wordDone(_code.length * 10 + (_left / _total * 50).round());
    effects.label(w / 2, h * .12, '+${score - before}', const Color(0xFF8CE99A));
    effects.burst(w / 2, h * .46, const Color(0xFF8CE99A), count: 24);
    _openFor = .55;
  }

  @override
  void paint(Canvas canvas) {
    final center = Offset(w / 2, h * .46);
    final r = min(h * .22, w * .3);
    scenery.paint(canvas, size, (c) {
      c.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF151B2B));
      // Steel plates
      final seam = Paint()
        ..color = const Color(0xFF0E1320)
        ..strokeWidth = 2;
      for (var x = 0.0; x <= w; x += 150) {
        c.drawLine(Offset(x, 0), Offset(x, h), seam);
      }
      for (var y = 0.0; y <= h; y += 150) {
        c.drawLine(Offset(0, y), Offset(w, y), seam);
      }
      c.drawCircle(center, r * 1.32, Paint()..color = const Color(0xFF2A3348));
      c.drawCircle(center, r * 1.2, Paint()..color = const Color(0xFF1D2436));
      for (var i = 0; i < 12; i++) {
        final a = i * pi / 6;
        c.drawCircle(center + Offset(cos(a), sin(a)) * r * 1.26, r * .035,
            Paint()..color = const Color(0xFF56627F));
      }
    });

    // Time left around the dial
    final share = (_left / _total).clamp(0.0, 1.0);
    final open = _openFor > 0;
    final color = open
        ? const Color(0xFF69DB7C)
        : share < .3
            ? const Color(0xFFFF6B6B)
            : const Color(0xFF4DABF7);
    canvas.drawArc(
        Rect.fromCircle(center: center, radius: r * 1.1),
        -pi / 2,
        2 * pi * (open ? 1 : share),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * .07
          ..strokeCap = StrokeCap.round
          ..color = color);

    // Dial
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(_dial);
    canvas.drawCircle(
        Offset.zero, r * .92, Paint()..color = const Color(0xFF39445E));
    final tick = Paint()
      ..color = const Color(0xFFCED4DA)
      ..strokeWidth = 2;
    for (var i = 0; i < 40; i++) {
      final a = i * pi / 20;
      final d = Offset(cos(a), sin(a));
      canvas.drawLine(d * r * .88, d * r * (i % 5 == 0 ? .74 : .8), tick);
    }
    canvas.drawCircle(
        Offset.zero, r * .5, Paint()..color = const Color(0xFF232C42));
    for (var i = 0; i < 3; i++) {
      final a = i * 2 * pi / 3 - pi / 2;
      canvas.drawLine(
          Offset.zero,
          Offset(cos(a), sin(a)) * r * .42,
          Paint()
            ..color = const Color(0xFFADB5BD)
            ..strokeWidth = r * .09
            ..strokeCap = StrokeCap.round);
    }
    canvas.drawCircle(Offset.zero, r * .14, Paint()..color = color);
    canvas.restore();
    canvas.drawPath(
        Path()
          ..moveTo(center.dx - 7, center.dy - r * 1.02)
          ..lineTo(center.dx + 7, center.dy - r * 1.02)
          ..lineTo(center.dx, center.dy - r * .88)
          ..close(),
        Paint()..color = Colors.white);

    // Code
    final n = _code.length;
    if (n == 0) return;
    final cell = min(50.0 * min(textScale, 1.3), (w - 24) / n);
    final shake = _shake > 0 ? sin(time * 70) * 6 * _shake * 2 : 0.0;
    var x = w / 2 - cell * n / 2 + shake;
    final y = h * .88;
    for (var i = 0; i < n; i++, x += cell) {
      final done = i < _typed, current = i == _typed && !open;
      final box = RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset(x + cell / 2, y),
              width: cell - 5,
              height: min(cell * 1.25, 58 * textScale)),
          const Radius.circular(8));
      canvas.drawRRect(
          box,
          Paint()
            ..color = done ? const Color(0xFF1E4D33) : const Color(0xFF222B40));
      canvas.drawRRect(
          box,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = current ? 2.5 : 1
            ..color = done
                ? const Color(0xFF51CF66)
                : current
                    ? color
                    : const Color(0xFF3B4764));
      GameText.center(canvas, _code[i], Offset(x + cell / 2, y), cell * .56,
          done ? const Color(0xFF8CE99A) : Colors.white, mono: true);
    }
  }
}
