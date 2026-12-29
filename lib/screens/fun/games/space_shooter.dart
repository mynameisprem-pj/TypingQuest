// ignore_for_file: library_private_types_in_public_api
import 'dart:math';
import 'package:flutter/material.dart';
import '../arcade/arcade_game.dart';
import 'space_art.dart';

const _kCadetWords = [
  'cat', 'dog', 'run', 'sun', 'hat', 'top', 'car', 'big', 'fly', 'hot',
  'cup', 'pen', 'box', 'red', 'sky', 'ant', 'egg', 'ice', 'owl', 'rat',
  'sea', 'arm', 'bay', 'cow', 'dew', 'elm', 'fan', 'fog', 'gem', 'hen',
  'ivy', 'jaw', 'keg', 'lip', 'mob', 'nap', 'ore', 'pay', 'quo',
];
const _kPilotWords = [
  'apple', 'table', 'chair', 'house', 'water', 'light', 'plant', 'river',
  'stone', 'cloud', 'music', 'dance', 'sleep', 'dream', 'smile', 'happy',
  'smart', 'great', 'world', 'earth', 'class', 'school', 'study', 'learn',
  'write', 'climb', 'think', 'focus', 'start', 'brave', 'Nepal', 'tiger',
  'eagle', 'lotus', 'peace', 'faith', 'grace', 'pilot', 'speed', 'laser',
  'comet', 'orbit', 'lunar', 'solar', 'probe', 'radar', 'craft', 'boost',
  'cargo', 'flare',
];
const _kCommanderWords = [
  'elephant', 'keyboard', 'mountain', 'beautiful', 'computer', 'adventure',
  'champion', 'umbrella', 'discover', 'knowledge', 'together', 'celebrate',
  'butterfly', 'wonderful', 'practice', 'question', 'remember', 'solution',
  'challenge', 'fantastic', 'astronaut', 'telescope', 'spaceship', 'navigator',
  'commander', 'atmosphere', 'constellation', 'acceleration', 'determination',
  'extraordinary', 'accomplishment', 'masterpiece',
];

// Boss sentences
const _kBossSentences = [
  'defend the galaxy from alien invaders',
  'type fast to save the earth from destruction',
  'the commander fires the final laser blast',
  'speed and accuracy win the space battle',
  'brave pilots never give up in a fight',
];

class _Ship extends WordTarget {
  _Ship(super.word, super.x, super.y, this.speed, this.color, {this.boss = false});
  final double speed;
  final Color color;
  final bool boss;
}

class SpaceShooter extends ArcadeGame with TargetTyping<_Ship> {
  SpaceShooter(super.level) {
    lives = 3;
  }

  static const _spawnEvery = [3.2, 2.2, 1.4];
  static const _speeds = [(30.0, 55.0), (55.0, 90.0), (85.0, 140.0)];
  static const _maxShips = [4, 6, 9];
  static const _bank = [_kCadetWords, _kPilotWords, _kCommanderWords];

  late final _spawn = Every(_spawnEvery[level], first: .3);
  final _shots = Shots();
  late final _stars = List.generate(
      70,
      (_) => (rng.nextDouble(), rng.nextDouble(), .4 + rng.nextDouble() * 1.4));
  int _kills = 0;
  int _bossesDue = 0;
  double _bossDelay = 0;
  double _hurt = 0, _tilt = 0;

  double get _ground => h - 34;
  bool get _bossAlive => live.any((s) => s.boss);

  @override
  String get outcome => 'Your ship was destroyed';
  @override
  List<HudItem> get hud => [HudItem('ships', '$_kills')];
  @override
  double urgency(_Ship t) => t.y;

  @override
  void update(double dt) {
    _shots.update(dt, effects);
    _hurt = max(0, _hurt - dt);

    _spawn.interval = max(.6, _spawnEvery[level] / ramp);
    if (_bossesDue > 0) {
      _bossDelay -= dt;
      if (_bossDelay <= 0) _spawnBoss();
    } else if (!_bossAlive && _spawn.tick(dt) && live.length < _maxShips[level]) {
      final word = pickWord(_bank[level], live.map((t) => t.word));
      final (a, b) = _speeds[level];
      targets.add(_Ship(
        word,
        between(50, max(60, w - 50)),
        -30,
        between(a, b) * speedY,
        word.length <= 4
            ? const Color(0xFF50FA7B)
            : word.length <= 7
                ? const Color(0xFFFFD93D)
                : const Color(0xFFFF6E6E),
      ));
    }

    for (final s in targets) {
      if (s.done) {
        s.gone += dt;
        continue;
      }
      s.y += s.speed * (s.boss ? 1 : 1 + (ramp - 1) * .4) * dt;
      if (s.y > _ground - 20) {
        effects.burst(s.x, s.y, const Color(0xFFFF6E6E), count: 20);
        retire(s);
        s.gone = 1;
        _hurt = .4;
        if (s.boss) lives = max(1, lives! - 1);
        loseLife();
      }
    }
    targets.removeWhere((s) => s.gone > .25);
    final aim = locked == null
        ? 0.0
        : atan2(locked!.x - w / 2, _ground - 30 - locked!.y);
    _tilt += (aim - _tilt) * min(1, dt * 14);
  }

  void _spawnBoss() {
    _bossesDue--;
    final sentence = pick(_kBossSentences);
    // Enough time to type it at an easy pace for the level.
    final seconds = sentence.length * const [1.0, .55, .34][level] + 4;
    targets.add(_Ship(sentence, w / 2, -40, (_ground + 20) / seconds,
        const Color(0xFFFF5C8A),
        boss: true));
    announce('Boss ship approaching');
  }

  @override
  void onLetter(_Ship target) => _shots.fire(w / 2, _ground - 34, target, target.color,
      last: target.typed == target.word.length);

  @override
  void onComplete(_Ship t) {
    _kills++;
    final before = score;
    wordDone(t.word.replaceAll(' ', '').length * 10);
    if (t.boss) score += 500;
    effects.label(t.x, t.y - 20, '+${score - before}', t.color);
    if (!t.boss && _kills % 10 == 0) {
      _bossesDue++;
      _bossDelay = .8;
    }
  }

  @override
  void onBackspace() {
    if (locked?.boss != true) super.onBackspace();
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
              colors: [Color(0xFF050A18), Color(0xFF0C1A3A), Color(0xFF0A1228)],
            ).createShader(Offset.zero & size));
      final p = Paint();
      for (final (x, y, r) in _stars) {
        c.drawCircle(Offset(x * w, y * h), r,
            p..color = Colors.white.withValues(alpha: .25 + r * .3));
      }
      c.drawRect(Rect.fromLTRB(0, _ground, w, h),
          Paint()..color = const Color(0xFF12305C));
      c.drawLine(Offset(0, _ground), Offset(w, _ground),
          Paint()..color = const Color(0xFF4DA3E0)..strokeWidth = 1.5);
    });
    for (final s in targets) {
      final box = s.boss ? const Size(130, 78) : const Size(62, 44);
      canvas.save();
      canvas.translate(s.x - box.width / 2, s.y - box.height / 2);
      if (s.boss) {
        BossPainter(s.color, .5 + .5 * sin(time * 4), s.done).paint(canvas, box);
      } else {
        AlienPainter(s.color, s == locked, s.done).paint(canvas, box);
      }
      canvas.restore();
    }
    _shots.paint(canvas);
    canvas.save();
    canvas.translate(w / 2 - 28, _ground - 62);
    ShipPainter(.5 + .5 * sin(time * 30), _hurt > 0, _tilt * .5)
        .paint(canvas, const Size(56, 66));
    canvas.restore();
    for (final s in live) {
      if (s != locked) _label(canvas, s);
    }
    if (locked != null) _label(canvas, locked!);
  }

  void _label(Canvas canvas, _Ship s) => drawWord(
      canvas, s.word, s.typed, Offset(s.x, s.y + (s.boss ? 56 : 36)),
      accent: s.color, active: s == locked);
}
