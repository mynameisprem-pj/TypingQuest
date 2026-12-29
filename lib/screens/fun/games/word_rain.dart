// ignore_for_file: library_private_types_in_public_api
import 'dart:math';
import 'package:flutter/material.dart';
import '../arcade/arcade_game.dart';

const _kEasyWords = [
  'cat','dog','sun','run','hat','top','car','big','fly','hot','cup','pen',
  'box','red','blue','fish','hand','milk','door','tree','bird','frog','cake',
  'book','ball','fire','rain','star','wind','leaf','rock','snow','path','love',
];
const _kMediumWords = [
  'apple','table','chair','house','water','light','plant','river','stone','cloud',
  'music','dance','sleep','dream','smile','happy','smart','great','world','earth',
  'class','school','study','learn','teach','write','climb','think','focus','start',
  'Nepal','mount','tiger','eagle','lotus','brave','proud','peace','faith','grace',
];
const _kHardWords = [
  'elephant','keyboard','mountain','beautiful','computer','adventure','champion',
  'umbrella','discover','knowledge','together','celebrate','treasure','butterfly',
  'practice','question','remember','solution','challenge','fantastic','wonderful',
];

class _Drop extends WordTarget {
  _Drop(super.word, super.x, super.y, this.speed, this.color);
  final double speed;
  final Color color;
}

class WordRain extends ArcadeGame with TargetTyping<_Drop> {
  WordRain(super.level) {
    lives = 3;
  }

  static const _spawnEvery = [3.0, 2.0, 1.2];
  static const _speeds = [(40.0, 70.0), (65.0, 110.0), (100.0, 160.0)];
  static const _maxWords = [5, 7, 10];
  static const _colors = [
    Color(0xFF5C7CFA), Color(0xFF20C997), Color(0xFFFF6B6B),
    Color(0xFFE8A200), Color(0xFF9775FA), Color(0xFF339AF0),
  ];
  late final _bank = switch (level) {
    0 => _kEasyWords,
    1 => [..._kEasyWords, ..._kMediumWords],
    _ => [..._kMediumWords, ..._kHardWords],
  };
  late final _spawn = Every(_spawnEvery[level], first: .4);

  double get _ground => h - 22;

  @override
  String get outcome => 'Three words got through';
  @override
  List<HudItem> get hud => [HudItem('words', '$words')];
  @override
  double urgency(_Drop t) => t.y;

  @override
  void update(double dt) {
    _spawn.interval = max(.5, _spawnEvery[level] / ramp);
    if (_spawn.tick(dt) && live.length < _maxWords[level]) {
      final word = pickWord(_bank, live.map((t) => t.word));
      final (a, b) = _speeds[level];
      final half = word.length * 6 * textScale + 16;
      targets.add(_Drop(word, between(half, max(half + 1, w - half)), -20,
          between(a, b) * speedY, pick(_colors)));
    }
    for (final t in targets) {
      if (t.done) {
        t.gone += dt * 5;
        continue;
      }
      t.y += t.speed * (1 + (ramp - 1) * .4) * dt;
      if (t.y > _ground - 14) {
        retire(t);
        t.gone = 1;
        effects.burst(t.x, _ground, const Color(0xFFFF6B6B));
        loseLife();
      }
    }
    targets.removeWhere((t) => t.gone >= 1);
  }

  @override
  void onComplete(_Drop t) {
    final before = score;
    final danger = (t.y / _ground).clamp(0.0, 1.0);
    wordDone((t.word.length * 10 * (1 + danger * .5)).round());
    effects.burst(t.x, t.y, t.color);
    effects.label(t.x, t.y - 16, '+${score - before}', t.color);
  }

  @override
  void paint(Canvas canvas) {
    scenery.paint(canvas, size, (c) {
      c.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFF4F6FA), Color(0xFFEAEFFF)],
            ).createShader(Offset.zero & size));
      c.drawRect(Rect.fromLTRB(0, _ground, w, h),
          Paint()..color = const Color(0xFFFFE3E3));
      c.drawLine(Offset(0, _ground), Offset(w, _ground),
          Paint()..color = const Color(0xFFFF8787)..strokeWidth = 2);
    });
    for (final t in live) {
      drawWord(canvas, t.word, t.typed, Offset(t.x, t.y),
          accent: t.color, active: t == locked, light: true, fontSize: 17);
    }
  }
}
