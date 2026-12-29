import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../../services/sound_service.dart';

class HudItem {
  final String label, value;
  const HudItem(this.label, this.value);
  @override
  bool operator ==(Object other) =>
      other is HudItem && other.label == label && other.value == value;
  @override
  int get hashCode => Object.hash(label, value);
}

/// Rules, state and drawing of one game. The shell ([ArcadeScreen]) owns the
/// clock, input, menus and scores, and calls in here.
///
/// Nothing in a game may use timers: everything advances through [update], so
/// pausing and slow frames cannot put it out of step.
abstract class ArcadeGame {
  ArcadeGame(this.level);

  /// 0 easy, 1 medium, 2 hard.
  int level;
  final Random rng = Random();

  /// Play area in game units. At least about 460 tall on normal screens;
  /// small screens are scaled down to fit.
  Size size = const Size(800, 600);

  /// Set once [size] is the real one.
  bool laidOut = false;

  /// Multiply font sizes by this to keep text readable when scaled down.
  double textScale = 1;
  double get w => size.width;
  double get h => size.height;

  int score = 0, combo = 0, maxCombo = 0;
  int hits = 0, misses = 0, words = 0;
  int? lives;
  double time = 0;
  bool over = false, won = false;

  /// One line for the results page, e.g. "Second place".
  String get outcome => 'Game over';

  /// The only character that is right now, if there is exactly one.
  String? get nextChar => null;

  /// Whether the shell shows lives as hearts.
  bool get showHearts => true;

  final Effects effects = Effects();
  final Scenery scenery = Scenery();

  String? _banner;
  double _bannerLeft = 0;

  /// Shows a short announcement over the game.
  void announce(String text, {double seconds = 1.8}) {
    _banner = text;
    _bannerLeft = seconds;
  }

  /// Grows slowly from 1, for games that would otherwise never get harder.
  double get ramp => 1 + time / 100;

  /// Speeds are written for a 900 x 700 area; these adapt them to the screen
  /// so a small phone leaves about as much time to react.
  double get speedX => (w / 900).clamp(.5, 1.25);
  double get speedY => (h / 700).clamp(.55, 1.2);

  /// Typed part of the current word.
  String get input => '';

  /// Lets go of the current word.
  void release() {}

  /// Items besides score and lives.
  List<HudItem> get hud => const [];

  /// Extra lines for the results page.
  List<HudItem> get summary => const [];

  void start() {}
  void update(double dt);
  void paint(Canvas canvas);

  /// One step of the clock, called by the shell.
  void step(double dt) {
    time += dt;
    effects.update(dt);
    if (_bannerLeft > 0) _bannerLeft -= dt;
    update(dt);
  }

  void render(Canvas canvas) {
    paint(canvas);
    effects.paint(canvas, textScale);
    final text = _banner;
    if (text != null && _bannerLeft > 0) {
      final size = 26 * textScale;
      final tp = GameText.layout(text, size, Colors.white);
      final at = Offset(w / 2, h * .32);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: at,
                  width: tp.width + size * 1.6,
                  height: tp.height + size * .8),
              Radius.circular(size * .4)),
          Paint()..color = const Color(0xCC0B1020));
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    }
  }

  void onChar(String char);
  void onBackspace() {}

  double get wpm => time < 1 ? 0 : hits / 5 / (time / 60);
  double get accuracy =>
      hits + misses == 0 ? 100 : hits / (hits + misses) * 100;
  int get comboMultiplier => combo >= 10 ? 3 : (combo >= 5 ? 2 : 1);

  void hit() {
    hits++;
    SoundService().playKeyClick();
  }

  void miss() {
    misses++;
    combo = 0;
    SoundService().playError();
  }

  void wordDone(int points) {
    words++;
    combo++;
    maxCombo = max(maxCombo, combo);
    score += points * comboMultiplier * (level + 1);
    if (words % 5 == 0) SoundService().playStreak();
  }

  void loseLife() {
    combo = 0;
    lives = max(0, (lives ?? 1) - 1);
    SoundService().playError();
    if (lives == 0) over = true;
  }

  double between(double a, double b) => a + rng.nextDouble() * (b - a);
  T pick<T>(List<T> from) => from[rng.nextInt(from.length)];

  /// A word whose first letter is not already in play, so the first key always
  /// selects one target.
  String pickWord(List<String> bank, Iterable<String> inPlay) {
    final used = {for (final w in inPlay) w[0].toLowerCase()};
    final free = bank.where((w) => !used.contains(w[0].toLowerCase())).toList();
    return pick(free.isEmpty ? bank : free).toLowerCase();
  }
}

/// Something on screen that is destroyed by typing its word.
class WordTarget {
  WordTarget(this.word, this.x, this.y);
  final String word;
  double x, y;

  /// Typing this one is a mistake, so it is never suggested.
  bool get avoid => false;
  int typed = 0;
  bool done = false;

  /// Seconds since [done], for exit animations.
  double gone = 0;
}

/// Pick a target with its first letter, then finish it. Backspace lets go.
mixin TargetTyping<T extends WordTarget> on ArcadeGame {
  /// All targets, including finished ones that are still animating.
  final List<T> targets = [];
  T? locked;

  Iterable<T> get live => targets.where((t) => !t.done);

  /// True right after a wrong key. The Backspace that usually follows is a
  /// habit from normal typing and must not throw away the current word.
  bool _justMissed = false;

  /// The most urgent target wins when several start with the same letter.
  double urgency(T target);
  void onLetter(T target) {}
  void onComplete(T target);

  @override
  String? get nextChar {
    final t = locked;
    if (t != null) return t.word[t.typed];
    final wanted = live.where((t) => !t.avoid);
    return wanted.length == 1 ? wanted.first.word[0] : null;
  }

  /// Marks a target finished and lets go of it if it was being typed.
  void retire(T target) {
    target.done = true;
    if (locked == target) locked = null;
  }

  @override
  void onChar(String char) {
    final c = char.toLowerCase();
    var t = locked;
    if (t == null) {
      for (final candidate in live) {
        if (candidate.word[0].toLowerCase() != c) continue;
        if (t == null || urgency(candidate) > urgency(t)) t = candidate;
      }
      if (t == null) {
        // A stray space after finishing a word is a habit, not a mistake.
        if (c != ' ') _wrong();
        return;
      }
      locked = t;
    } else if (t.word[t.typed].toLowerCase() != c) {
      _wrong();
      return;
    }
    _justMissed = false;
    t.typed++;
    hit();
    onLetter(t);
    if (!t.done && t.typed >= t.word.length) {
      retire(t);
      onComplete(t);
    }
  }

  @override
  String get input => locked?.word.substring(0, locked!.typed) ?? '';

  @override
  void release() {
    _justMissed = false;
    locked?.typed = 0;
    locked = null;
  }

  void _wrong() {
    _justMissed = true;
    miss();
  }

  @override
  void onBackspace() {
    if (_justMissed) {
      _justMissed = false;
      return;
    }
    release();
  }
}

/// Text drawing with laid-out paragraphs reused between frames.
abstract final class GameText {
  static final Map<(String, double, int, bool), TextPainter> _cache = {};

  static TextPainter layout(String s, double size, Color color,
      {bool mono = false}) {
    final key = (s, size, color.toARGB32(), mono);
    final hit = _cache.remove(key);
    if (hit != null) return _cache[key] = hit; // most recent last
    if (_cache.length > 300) _cache.remove(_cache.keys.first)?.dispose();
    return _cache[key] = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontSize: size,
          color: color,
          fontWeight: FontWeight.w600,
          fontFamily: mono ? 'monospace' : null,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  static void center(Canvas canvas, String s, Offset at, double size,
      Color color, {bool mono = false}) {
    final tp = layout(s, size, color, mono: mono);
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  }
}

/// A soft light. Much cheaper to draw than a blurred circle.
void softGlow(Canvas canvas, Offset at, double radius, Color color) =>
    canvas.drawCircle(
        at,
        radius,
        Paint()
          ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: at, radius: radius)));

/// Label with the word to type, typed letters dimmed.
extension WordTags on ArcadeGame {
  void drawWord(
    Canvas canvas,
    String word,
    int typed,
    Offset at, {
    required Color accent,
    bool active = false,
    bool light = false,
    double fontSize = 16,
  }) {
    final size = fontSize * textScale;
    final shown = word.replaceAll(' ', '\u00A0');
    final charWidth = GameText.layout('0', size, Colors.white).width;
    // Long phrases scroll so the next letter is always visible.
    final fits = max(8, ((w - 40) / charWidth).floor());
    var from = 0;
    if (shown.length > fits) {
      from = (typed - 5).clamp(0, shown.length - fits);
    }
    final to = min(shown.length, from + fits);
    final done = shown.substring(from, max(from, typed));
    final rest = shown.substring(max(from, typed), to);

    final a = GameText.layout(
        done, size, light ? const Color(0xFFADB5D0) : const Color(0xFF7D88A8));
    final b = GameText.layout(
        rest, size, light ? const Color(0xFF1A1D2E) : Colors.white);
    final width = (done.isEmpty ? 0.0 : a.width) + (rest.isEmpty ? 0.0 : b.width);
    final pad = size * .55;
    final half = width / 2 + pad;
    final x = at.dx
        .clamp(min<double>(half + 4, w / 2), max<double>(w - half - 4, w / 2));
    final y = max(at.dy, size);
    final box = RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset(x, y), width: half * 2, height: size * 1.75),
        Radius.circular(size * .45));
    canvas.drawRRect(
        box, Paint()..color = light ? Colors.white : const Color(0xE60B1020));
    canvas.drawRRect(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = active ? 2 * textScale : 1
          ..color = active ? accent : accent.withValues(alpha: .55));
    var left = x - width / 2;
    if (done.isNotEmpty) {
      a.paint(canvas, Offset(left, y - a.height / 2));
      left += a.width;
    }
    if (rest.isNotEmpty) b.paint(canvas, Offset(left, y - b.height / 2));
  }
}

class _Spark {
  double x, y, vx, vy, life;
  final double size;
  final Color color;
  _Spark(this.x, this.y, this.vx, this.vy, this.life, this.size, this.color);
}

class _Float {
  double x, y, life = 1;
  final String text;
  final Color color;
  _Float(this.x, this.y, this.text, this.color);
}

/// Short-lived sparks and score labels.
class Effects {
  final Random _rng = Random();
  final List<_Spark> _sparks = [];
  final List<_Float> _floats = [];
  static final _paint = Paint();

  void burst(double x, double y, Color color, {int count = 14, double speed = 200}) {
    for (var i = 0; i < count; i++) {
      final a = _rng.nextDouble() * 2 * pi;
      final v = speed * (.3 + _rng.nextDouble() * .7);
      _sparks.add(_Spark(x, y, cos(a) * v, sin(a) * v - speed * .3, 1,
          2 + _rng.nextDouble() * 3.5, i % 4 == 0 ? Colors.white : color));
    }
    if (_sparks.length > 160) _sparks.removeRange(0, _sparks.length - 160);
  }

  void label(double x, double y, String text, Color color) {
    // Repeated labels would be drawn on top of each other.
    _floats.removeWhere((f) => (f.x - x).abs() < 30 && (f.y - y).abs() < 18);
    _floats.add(_Float(x, y, text, color));
    if (_floats.length > 10) _floats.removeAt(0);
  }

  void update(double dt) {
    for (final s in _sparks) {
      s.life -= dt * 1.8;
      s.x += s.vx * dt;
      s.y += s.vy * dt;
      s.vy += 260 * dt;
    }
    _sparks.removeWhere((s) => s.life <= 0);
    for (final f in _floats) {
      f.life -= dt * 1.1;
      f.y -= 45 * dt;
    }
    _floats.removeWhere((f) => f.life <= 0);
  }

  void paint(Canvas canvas, double textScale) {
    for (final s in _sparks) {
      canvas.drawCircle(Offset(s.x, s.y), s.size * s.life,
          _paint..color = s.color.withValues(alpha: s.life));
    }
    for (final f in _floats) {
      GameText.center(canvas, f.text, Offset(f.x, f.y), 15 * textScale,
          f.color.withValues(alpha: (f.life * 10).ceil() / 10));
    }
  }
}

/// Runs an action every [interval] seconds of game time.
class Every {
  Every(this.interval, {double? first}) : _left = first ?? interval;
  double interval;
  double _left;
  double get left => _left;
  bool tick(double dt) {
    _left -= dt;
    if (_left > 0) return false;
    _left = interval;
    return true;
  }
}

class _Shot {
  double x, y;
  final WordTarget target;
  final Color color;
  final bool last;
  _Shot(this.x, this.y, this.target, this.color, this.last);
}

/// Projectiles that home in on their target. Purely visual: the target is
/// already resolved when the shot is fired.
class Shots {
  final List<_Shot> _shots = [];

  void fire(double x, double y, WordTarget target, Color color,
          {bool last = false}) =>
      _shots.add(_Shot(x, y, target, color, last));

  void update(double dt, Effects effects) {
    for (final s in _shots) {
      final dx = s.target.x - s.x, dy = s.target.y - s.y;
      final distance = sqrt(dx * dx + dy * dy);
      final step = 1100 * dt;
      if (distance <= step) {
        s.x = double.nan;
        effects.burst(s.target.x, s.target.y, s.color,
            count: s.last ? 18 : 3, speed: s.last ? 220 : 90);
      } else {
        s.x += dx / distance * step;
        s.y += dy / distance * step;
      }
    }
    _shots.removeWhere((s) => s.x.isNaN);
  }

  void paint(Canvas canvas) {
    final p = Paint();
    for (final s in _shots) {
      final r = s.last ? 5.0 : 3.0;
      canvas.drawCircle(Offset(s.x, s.y), r * 2.2,
          p..color = s.color.withValues(alpha: .25));
      canvas.drawCircle(Offset(s.x, s.y), r, p..color = s.color);
      canvas.drawCircle(Offset(s.x, s.y), r * .5, p..color = Colors.white);
    }
  }
}

/// Records scenery once and replays it until [key] changes.
class Scenery {
  ui.Picture? _picture;
  Object? _key;

  void paint(Canvas canvas, Object key, void Function(Canvas) draw) {
    if (key != _key) {
      _key = key;
      _picture?.dispose();
      final recorder = ui.PictureRecorder();
      draw(Canvas(recorder));
      _picture = recorder.endRecording();
    }
    canvas.drawPicture(_picture!);
  }

  void dispose() => _picture?.dispose();
}
