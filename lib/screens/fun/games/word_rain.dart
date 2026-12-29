// ignore_for_file: library_private_types_in_public_api
import 'dart:math';
import 'package:flutter/material.dart';
import '../../../theme/app_theme.dart';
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

/// Counts web fonts arriving, so words drawn before that are laid out again.
final ValueNotifier<int> _fontLoads = () {
  final loads = ValueNotifier(0);
  PaintingBinding.instance.systemFonts.addListener(() => loads.value++);
  return loads;
}();

class _Drop extends WordTarget {
  _Drop(super.word, super.x, super.y, this.speed, this.color);
  final double speed;
  final Color color;

  TextPainter? _text;
  Object? _textKey;

  /// Laid out again only when a letter was typed or the scale changed.
  TextPainter text(double size) {
    final key = (typed, size, _fontLoads.value);
    if (_textKey == key) return _text!;
    _textKey = key;
    final base = AppTheme.mono(size);
    return _text = TextPainter(
      text: TextSpan(style: base, children: [
        TextSpan(
            text: word.substring(0, typed),
            style: const TextStyle(
                color: AppTheme.primary, fontWeight: FontWeight.bold)),
        TextSpan(text: word.substring(typed)),
      ]),
      textDirection: TextDirection.ltr,
    )..layout();
  }
}

/// Soft gradient with slowly floating circles, also behind the menu.
void paintRainBackground(Canvas canvas, Size size, double seconds) {
  final rect = Offset.zero & size;
  canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF4F6FA), Color(0xFFEEF2FF)],
        ).createShader(rect));
  const circles = [
    (.15, .2, 120.0, Color(0xFF5C7CFA)),
    (.85, .15, 90.0, Color(0xFF20C997)),
    (.70, .7, 150.0, Color(0xFFB197FC)),
    (.10, .8, 80.0, Color(0xFFFFBE3D)),
    (.50, .4, 60.0, Color(0xFFFF6B6B)),
  ];
  final paint = Paint();
  for (final (i, (x, y, r, color)) in circles.indexed) {
    canvas.drawCircle(
        Offset(x * size.width + sin((seconds / 20 + i * .4) * 2 * pi) * 20,
            y * size.height + cos((seconds / 20 + i * .3) * 2 * pi) * 15),
        r,
        paint..color = color.withValues(alpha: .06));
  }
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
    Color(0xFFFFBE3D), Color(0xFFB197FC), Color(0xFF4DABF7),
    Color(0xFF63E6BE), Color(0xFFFF8CC8),
  ];
  // Not final: the level can be changed during a game.
  List<String> get _bank => switch (level) {
    0 => _kEasyWords,
    1 => [..._kEasyWords, ..._kMediumWords],
    _ => [..._kMediumWords, ..._kHardWords],
  };
  late final _spawn = Every(_spawnEvery[level], first: .4);

  double _shake = 0;

  double get _ground => h - 2;

  @override
  String get outcome => 'Three words got through';
  @override
  List<HudItem> get hud => [HudItem('words', '$words')];
  @override
  double urgency(_Drop t) => t.y;

  @override
  void update(double dt) {
    _shake = max(0, _shake - dt);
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
        t.gone += dt * 4;
        continue;
      }
      t.y += t.speed * (1 + (ramp - 1) * .4) * dt;
      if (t.y > _ground - 14) {
        retire(t);
        t.gone = 1;
        _shake = .4;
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
    effects.label(t.x, t.y - 16, '+${score - before}', AppTheme.success);
  }

  @override
  void paint(Canvas canvas) {
    paintRainBackground(canvas, size, time);
    canvas.save();
    canvas.translate(sin(_shake * 50) * _shake * 25, 0);
    canvas.drawRect(
        Rect.fromLTWH(0, _ground, w, 2),
        Paint()
          ..shader = LinearGradient(colors: [
            AppTheme.error.withValues(alpha: 0),
            AppTheme.error.withValues(alpha: .4),
            AppTheme.error.withValues(alpha: 0),
          ]).createShader(Rect.fromLTWH(0, _ground, w, 2)));
    for (final t in targets) {
      if (t != locked) _drawDrop(canvas, t);
    }
    if (locked != null) _drawDrop(canvas, locked!);
    canvas.restore();
  }

  void _drawDrop(Canvas canvas, _Drop t) {
    final active = t == locked;
    final fade = t.done ? max(0.0, 1 - t.gone) : 1.0;
    if (fade == 0) return;
    final k = textScale;
    final text = t.text(16 * k);
    final box = Rect.fromCenter(
        center: Offset.zero,
        width: text.width + 28 * k,
        height: text.height + 13 * k);
    RRect pill([double grow = 0]) =>
        RRect.fromRectAndRadius(box.inflate(grow), Radius.circular(20 * k));

    canvas.save();
    canvas.translate(
        t.x.clamp(min(box.width / 2 + 4, w / 2),
            max(w - box.width / 2 - 4, w / 2)).toDouble(),
        t.y);
    canvas.scale(t.done ? 1 + .3 * t.gone : (active ? 1.05 : 1));
    if (t.done) {
      canvas.saveLayer(
          box.inflate(12), Paint()..color = Color.fromRGBO(0, 0, 0, fade));
    }
    // Soft shadow in two steps, cheaper than a blur.
    final paint = Paint()
      ..color = t.color.withValues(alpha: active ? .12 : .05);
    canvas.drawRRect(pill(6), paint);
    canvas.drawRRect(pill(3), paint);
    canvas.drawRRect(
        pill(),
        Paint()
          ..color = active
              ? Color.lerp(Colors.white, t.color, .15)!
              : Colors.white);
    canvas.drawRRect(
        pill(),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = active ? 2 : 1.5
          ..color = active ? t.color : t.color.withValues(alpha: .4));
    text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
    if (t.done) canvas.restore();
    canvas.restore();
  }
}
