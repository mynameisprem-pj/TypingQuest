import 'dart:math';
import 'package:flutter/material.dart';
import '../../../data/word_bank.dart';
import '../arcade/arcade_game.dart';

class _Rival {
  _Rival(this.name, this.wpm, this.color, this.phase);
  final String name;
  final double wpm, phase;
  final Color color;
  double typed = 0;
  int? place;
}

/// The car moves as fast as the passage is typed.
class CarRace extends ArcadeGame {
  CarRace(super.level);

  static const _wpms = [[14.0, 21.0, 28.0], [32.0, 42.0, 52.0], [55.0, 68.0, 82.0]];
  static const _length = [28, 40, 50];
  static const _prizes = [500, 300, 150, 50];
  static const _mine = Color(0xFF4DABF7);

  late final String _text = randomWords(_length[level]).join(' ');
  late final _rivals = [
    _Rival('Vega', _wpms[level][0], const Color(0xFFFFD43B), 0),
    _Rival('Orion', _wpms[level][1], const Color(0xFFFF8787), 2),
    _Rival('Lyra', _wpms[level][2], const Color(0xFF69DB7C), 4),
  ];
  int _typed = 0;
  int _finished = 0;
  int _place = 0;
  double _countdown = 3;
  double _shown = 0, _speed = 0;
  bool _wrong = false;

  int get _position =>
      _place > 0 ? _place : 1 + _rivals.where((r) => r.typed > _typed).length;

  static const _ordinal = ['First', 'Second', 'Third', 'Fourth'];

  @override
  String get outcome => '${_ordinal[_place - 1]} place';
  @override
  String? get nextChar =>
      _countdown > 0 || _typed >= _text.length ? null : _text[_typed];
  @override
  List<HudItem> get hud => [
        HudItem('position', '$_position/4'),
        HudItem('wpm', '${time < 2 ? 0 : wpm.round()}'),
        HudItem('done', '${_typed * 100 ~/ _text.length}%'),
      ];
  @override
  List<HudItem> get summary => [HudItem('place', '$_place of 4')];

  @override
  void update(double dt) {
    if (_countdown > 0) {
      final before = _countdown.ceil();
      _countdown -= dt;
      time = 0;
      if (_countdown <= 0) {
        announce('Go', seconds: .8);
      } else if (_countdown.ceil() != before || before == 3) {
        announce('${_countdown.ceil()}', seconds: .9);
      }
      return;
    }
    for (final r in _rivals) {
      if (r.place != null) continue;
      final pace = r.wpm * (1 + .16 * sin(time * .7 + r.phase));
      r.typed += pace * 5 / 60 * dt;
      if (r.typed >= _text.length) {
        r.typed = _text.length.toDouble();
        r.place = ++_finished;
      }
    }
    final target = _typed.toDouble();
    final next = _shown + (target - _shown) * min(1, dt * 5);
    _speed = (next - _shown) / max(dt, 1e-4);
    _shown = next;
    // Let the car cross the line before the results appear.
    if (_place > 0 && _text.length - _shown < .3) over = true;
  }

  @override
  void onChar(String char) {
    if (_countdown > 0 || _place > 0) return;
    if (char != _text[_typed]) {
      _wrong = true;
      miss();
      return;
    }
    _wrong = false;
    _typed++;
    hit();
    final end = _typed == _text.length;
    if (end || char == ' ') {
      final start = _text.lastIndexOf(' ', _typed - 2) + 1;
      wordDone((_typed - start) * 5);
    }
    if (end) {
      _place = ++_finished;
      won = _place == 1;
      score += _prizes[_place - 1] * (level + 1);
    }
  }

  // ── Drawing ──────────────────────────────────────────────────────────────

  static const _pxPerChar = 26.0;

  @override
  void paint(Canvas canvas) {
    final roadTop = h * .34, roadBottom = h * .9;
    final lane = (roadBottom - roadTop) / 4;
    final myX = max(96.0, w * .3);
    final camera = _shown * _pxPerChar - myX;

    scenery.paint(canvas, size, (c) {
      c.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF16213E), Color(0xFF274472)],
            ).createShader(Rect.fromLTRB(0, 0, w, roadTop)));
      c.drawRect(Rect.fromLTRB(0, roadTop - 12, w, h),
          Paint()..color = const Color(0xFF24423A));
      c.drawRect(Rect.fromLTRB(0, roadTop, w, roadBottom),
          Paint()..color = const Color(0xFF2B2F3A));
    });

    // Skyline, moving slower than the road.
    final p = Paint()..color = const Color(0xFF1B2A4D);
    final shift = camera * .15;
    for (var i = (shift / 70).floor(); i * 70 - shift < w; i++) {
      final height = 24 + (i * 37 % 50).abs().toDouble();
      canvas.drawRect(
          Rect.fromLTWH(i * 70 - shift, roadTop - 12 - height, 52, height), p);
    }

    // Kerbs and lane marks
    final kerbShift = camera % 48;
    for (var x = -kerbShift - 48; x < w; x += 48) {
      p.color = const Color(0xFFE9ECEF);
      canvas.drawRect(Rect.fromLTWH(x, roadTop - 5, 24, 5), p);
      canvas.drawRect(Rect.fromLTWH(x, roadBottom, 24, 5), p);
      p.color = const Color(0xFFE03131);
      canvas.drawRect(Rect.fromLTWH(x + 24, roadTop - 5, 24, 5), p);
      canvas.drawRect(Rect.fromLTWH(x + 24, roadBottom, 24, 5), p);
      p.color = Colors.white.withValues(alpha: .3);
      for (var l = 1; l < 4; l++) {
        canvas.drawRect(Rect.fromLTWH(x, roadTop + l * lane - 1, 26, 2), p);
      }
    }

    // Start and finish lines, at the noses of the cars
    for (final at in [0, _text.length]) {
      final x = at * _pxPerChar - camera + 4;
      if (x < -20 || x > w + 20) continue;
      for (var i = 0; roadTop + i * 9 < roadBottom; i++) {
        final y = roadTop + i * 9;
        for (var j = 0; j < 2; j++) {
          canvas.drawRect(
              Rect.fromLTWH(x + j * 9, y, 9, min(9, roadBottom - y)),
              p..color = (i + j).isEven ? Colors.white : Colors.black);
        }
      }
    }

    final carHeight = min(30.0, lane * .62);
    void car(double typed, int l, Color color, String name, bool mine) {
      final x = typed * _pxPerChar - camera;
      final y = roadTop + (l + .5) * lane;
      final label = 12 * textScale;
      if (x < 0 || x > w + 70) {
        // Out of sight: an arrow with the gap.
        final behind = x < 0;
        final gap = (typed - _shown).abs().round();
        final tp = GameText.layout(
            behind ? '\u2039 $name $gap' : '$name $gap \u203A', label, color);
        tp.paint(canvas, Offset(behind ? 8 : w - tp.width - 8, y - tp.height / 2));
        return;
      }
      _drawCar(canvas, Offset(x, y), carHeight, color, time * 40);
      final tp = GameText.layout(name, label, Colors.white);
      tp.paint(canvas, Offset(max(4, x - carHeight * 2.3 - tp.width - 6), y - tp.height / 2));
      if (mine && _speed > 6) {
        final streak = Paint()
          ..color = Colors.white.withValues(alpha: min(.5, _speed / 40))
          ..strokeWidth = 2;
        for (var i = -1; i <= 1; i++) {
          final end = x - carHeight * 2.3;
          canvas.drawLine(Offset(end - 12 - _speed * 2, y + i * 7),
              Offset(end - 6, y + i * 7), streak);
        }
      }
    }

    car(_rivals[0].typed, 0, _rivals[0].color, _rivals[0].name, false);
    car(_rivals[1].typed, 1, _rivals[1].color, _rivals[1].name, false);
    car(_shown, 2, _mine, 'You', true);
    car(_rivals[2].typed, 3, _rivals[2].color, _rivals[2].name, false);

    // Whole race at a glance
    final track = Rect.fromLTRB(16, h * .95 - 2, w - 16, h * .95 + 2);
    canvas.drawRRect(RRect.fromRectAndRadius(track, const Radius.circular(2)),
        Paint()..color = Colors.white.withValues(alpha: .25));
    for (final (typed, color) in [
      for (final r in _rivals) (r.typed, r.color),
      (_shown, _mine),
    ]) {
      canvas.drawCircle(
          Offset(track.left + track.width * typed / _text.length, track.center.dy),
          color == _mine ? 7 : 5,
          Paint()..color = color);
    }

    drawWord(canvas, _text, _typed, Offset(w / 2, h * .13),
        accent: _wrong ? const Color(0xFFFF6B6B) : _mine,
        active: true,
        fontSize: 21);
  }

  /// Side view, nose at [nose].
  static void _drawCar(
      Canvas canvas, Offset nose, double height, Color color, double wheel) {
    final u = height / 10;
    canvas.save();
    canvas.translate(nose.dx - u * 22, nose.dy - u * 5);
    canvas.drawOval(Rect.fromLTWH(0, u * 9, u * 22, u * 2),
        Paint()..color = Colors.black38);
    final body = Path()
      ..moveTo(0, u * 8)
      ..lineTo(0, u * 4.4)
      ..quadraticBezierTo(u * 3, u * 3.6, u * 5, u * 3.4)
      ..quadraticBezierTo(u * 7.5, u * .2, u * 11, u * .2)
      ..quadraticBezierTo(u * 14, u * .4, u * 16, u * 3.6)
      ..quadraticBezierTo(u * 21, u * 4.2, u * 22, u * 6)
      ..lineTo(u * 22, u * 8)
      ..close();
    canvas.drawPath(body, Paint()..color = color);
    canvas.drawPath(
        Path()
          ..moveTo(u * 6.4, u * 3.6)
          ..quadraticBezierTo(u * 8.2, u * 1.2, u * 10.8, u * 1.1)
          ..quadraticBezierTo(u * 13, u * 1.3, u * 14.4, u * 3.6)
          ..close(),
        Paint()..color = const Color(0xFF16213E));
    canvas.drawRect(Rect.fromLTWH(u * 10.2, u * 1, u * .6, u * 2.7),
        Paint()..color = color);
    canvas.drawRect(Rect.fromLTWH(u * 20.6, u * 5, u * 1.2, u * 1),
        Paint()..color = const Color(0xFFFFF3BF));
    for (final x in [u * 5, u * 17]) {
      canvas.drawCircle(
          Offset(x, u * 8), u * 2.1, Paint()..color = const Color(0xFF11141C));
      canvas.drawCircle(
          Offset(x, u * 8), u * 1.1, Paint()..color = const Color(0xFFADB5BD));
      canvas.drawLine(
          Offset(x, u * 8),
          Offset(x + cos(wheel) * u, u * 8 + sin(wheel) * u),
          Paint()
            ..color = const Color(0xFF495057)
            ..strokeWidth = 1);
    }
    canvas.restore();
  }
}
