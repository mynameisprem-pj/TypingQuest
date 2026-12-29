// ignore_for_file: library_private_types_in_public_api
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../data/word_bank.dart';
import '../arcade/arcade_game.dart';

class _Buoy extends WordTarget {
  _Buoy(String word, this.slot) : super(word, 0, 0);
  final int slot;
  double age = 0;
}

/// Water keeps rolling towards the town. Each word pushes it back a little;
/// enough words break the wave and a stronger one follows.
class WordTsunami extends ArcadeGame with TargetTyping<_Buoy> {
  WordTsunami(super.level);

  static const _lengths = [(2, 4), (4, 6), (6, 12)];

  /// Letters per second needed to hold the first wave.
  static const _pressure = [1.0, 2.2, 3.4];

  /// Distance one letter pushes the water back; the beach is 1 wide.
  static const _push = .022;

  late final _bank = [
    for (final word in commonWords)
      if (word.length >= _lengths[level].$1 && word.length <= _lengths[level].$2)
        word,
  ];

  /// Gap between water and town, 1 to 0.
  double _gap = 1, _shownGap = 1;
  int _wave = 1, _left = 0;

  int get _goal => 8 + _wave * 2;

  @override
  String get outcome => 'The wave reached the town';
  @override
  List<HudItem> get hud => [
        HudItem('wave', '$_wave'),
        HudItem('words left', '$_left'),
        HudItem('distance', '${(_gap * 20).ceil() * 5} m'),
      ];
  @override
  List<HudItem> get summary => [HudItem('waves held', '${_wave - 1}')];

  @override
  double urgency(_Buoy t) => t.age;

  @override
  void start() {
    _left = _goal;
    announce('Wave 1');
  }

  @override
  void update(double dt) {
    for (var slot = 0; slot < 3; slot++) {
      if (live.any((b) => b.slot == slot)) continue;
      if (live.length >= _left) break;
      targets.add(_Buoy(pickWord(_bank, live.map((b) => b.word)), slot));
    }
    final speed = _pressure[level] * _push * (1 + (_wave - 1) * .16);
    // The last stretch is slower, so a close call can still be saved.
    _gap -= speed * dt * (_gap < .25 ? .7 : 1);
    _shownGap += (_gap - _shownGap) * min(1, dt * 6);
    if (_gap <= 0) {
      over = true;
      return;
    }
    final front = _front;
    for (final b in targets) {
      b.age += dt;
      if (b.done) {
        b.gone += dt * 3;
        continue;
      }
      b.x = front + 74 + sin(time * 1.3 + b.slot * 2) * 8;
      b.y = _seaTop + (h - _seaTop) * (.18 + b.slot * .3) +
          sin(time * 2 + b.slot) * 4;
    }
    targets.removeWhere((b) => b.gone >= 1);
  }

  double get _town => min(120, w * .24);
  double get _seaTop => h * .4;
  double get _front => _town + (w - 90 - _town) * _shownGap.clamp(0, 1);

  @override
  void miss() {
    super.miss();
    _gap -= .008;
  }

  @override
  void onComplete(_Buoy t) {
    final before = score;
    wordDone(t.word.length * 10);
    effects.burst(t.x, t.y, const Color(0xFF99E9F2), count: 18);
    effects.label(t.x, t.y - 24, '+${score - before}', Colors.white);
    _gap = min(1, _gap + _push * (t.word.length + 1));
    if (--_left > 0) return;
    score += 100 * _wave * (level + 1);
    _wave++;
    _left = _goal;
    _gap = 1;
    for (final b in live.toList()) {
      retire(b);
    }
    announce('Wave $_wave');
  }

  @override
  void paint(Canvas canvas) {
    final ground = h * .86;
    scenery.paint(canvas, size, (c) {
      c.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF22304F), Color(0xFF4A5D85), Color(0xFF8795B0)],
            ).createShader(Offset.zero & size));
      // Storm clouds
      for (var i = 0; i < 9; i++) {
        c.drawOval(
            Rect.fromCenter(
                center: Offset(w * i / 8, 14 + (i * 29 % 34).toDouble()),
                width: w * .26 + 60,
                height: 50),
            Paint()..color = const Color(0xFF1B2540).withValues(alpha: .55));
      }
      // Beach
      c.drawPath(
          Path()
            ..moveTo(0, ground - 26)
            ..lineTo(_town, ground - 20)
            ..quadraticBezierTo(w * .5, ground, w, ground + 26)
            ..lineTo(w, h)
            ..lineTo(0, h)
            ..close(),
          Paint()..color = const Color(0xFFD9C08C));
      _drawTown(c, ground - 22);
    });

    final front = _front;
    for (final (offset, color, speed) in const [
      (-14.0, Color(0xFF1971C2), 1.6),
      (6.0, Color(0xFF1864AB), 2.1),
      (30.0, Color(0xFF0B4A82), 1.2),
    ]) {
      canvas.drawPath(_wavePath(front + offset, offset, speed),
          Paint()..color = color);
    }
    // Foam along the crest
    final foam = Paint()..color = Colors.white.withValues(alpha: .85);
    for (var i = 0; i < 16; i++) {
      final y = _seaTop + (h - _seaTop) * i / 15;
      final x = _edge(front - 14, y, -14, 1.6);
      canvas.drawCircle(
          Offset(x + 3, y), 4 + 2.5 * sin(time * 5 + i * 1.7).abs(), foam);
    }
    for (final b in live) {
      if (b != locked) _label(canvas, b);
    }
    if (locked != null) _label(canvas, locked!);
  }

  void _label(Canvas canvas, _Buoy b) =>
      drawWord(canvas, b.word, b.typed, Offset(b.x, b.y),
          accent: const Color(0xFF66D9E8), active: b == locked, fontSize: 19);

  /// Horizontal position of the water's face at height [y]: the crest curls
  /// over towards the town.
  double _edge(double front, double y, double seed, double speed) {
    final t = ((y - _seaTop) / (h - _seaTop)).clamp(0.0, 1.0);
    return front + 46 * sin(t * pi) + sin(time * speed + t * 7 + seed) * 5;
  }

  Path _wavePath(double front, double seed, double speed) {
    final path = Path();
    for (var i = 0; i <= 14; i++) {
      final y = _seaTop + (h - _seaTop) * i / 14;
      final x = _edge(front, y, seed, speed);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    path
      ..lineTo(w + 60, h)
      ..lineTo(w + 60, _seaTop - 20);
    // Back of the wave, sloping up from the crest
    path.quadraticBezierTo(front + 90, _seaTop - 46 + sin(time * speed) * 5,
        _edge(front, _seaTop, seed, speed), _seaTop);
    return path..close();
  }

  void _drawTown(Canvas c, double ground) {
    const walls = [Color(0xFFE9ECEF), Color(0xFFFFD8A8), Color(0xFFD0EBFF)];
    final width = _town / 3.4;
    for (var i = 0; i < 3; i++) {
      final height = 46.0 + (i * 23 % 34);
      final x = 4 + i * (width + 3);
      c.drawRect(Rect.fromLTWH(x, ground - height, width, height + 6),
          Paint()..color = walls[i]);
      c.drawPath(
          Path()
            ..moveTo(x - 3, ground - height)
            ..lineTo(x + width / 2, ground - height - 18)
            ..lineTo(x + width + 3, ground - height)
            ..close(),
          Paint()..color = const Color(0xFFC92A2A));
      final glass = Paint()..color = const Color(0xFF495057);
      for (var y = ground - height + 9; y < ground - 14; y += 18) {
        c.drawRect(Rect.fromLTWH(x + width * .2, y, width * .22, 9), glass);
        c.drawRect(Rect.fromLTWH(x + width * .58, y, width * .22, 9), glass);
      }
    }
  }
}
