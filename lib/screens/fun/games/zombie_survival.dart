import 'dart:math';
import 'package:flutter/material.dart';
import '../arcade/arcade_game.dart';
import 'zombie_art.dart';

const _kEasyWords = [
  'cat', 'dog', 'run', 'sun', 'hat', 'cup', 'pen', 'box', 'red', 'sky',
  'ant', 'egg', 'ice', 'owl', 'rat', 'arm', 'fan', 'fog', 'gem', 'hen',
  'jaw', 'lip', 'nap', 'pay', 'dig', 'log', 'mud', 'rot', 'sap', 'web',
  'zap', 'claw', 'dead', 'doom', 'gore', 'howl', 'lurch', 'moan',
];
const _kMediumWords = [
  'brain', 'flesh', 'groan', 'horde', 'swarm', 'curse', 'crypt', 'blood',
  'crawl', 'decay', 'grave', 'haunt', 'lurk', 'night', 'panic', 'scream',
  'stalk', 'undead', 'vault', 'waste', 'apple', 'table', 'chair', 'house',
  'water', 'light', 'plant', 'river', 'stone', 'cloud', 'music', 'dance',
  'sleep', 'dream', 'smile', 'happy', 'smart', 'great', 'world', 'focus',
];
const _kHardWords = [
  'nightmare', 'infection', 'outbreak', 'shambling', 'graveyard',
  'relentless', 'survivor', 'barricade', 'apocalypse', 'desperate',
  'eliminate', 'devastate', 'overwhelm', 'catastrophe', 'unstoppable',
  'dangerous', 'terrifying', 'bloodthirsty', 'merciless', 'destruction',
];

class ZombieSurvival extends ArcadeGame with TargetTyping<Zombie> {
  ZombieSurvival(super.level) {
    lives = _hp[level];
  }

  static const _hp = [10, 8, 6];
  static const _spawnEvery = [3.5, 2.4, 1.5];
  static const _speeds = [(28.0, 50.0), (48.0, 85.0), (75.0, 130.0)];
  static const _maxZombies = [4, 7, 10];
  static const _bank = [_kEasyWords, _kMediumWords, _kHardWords];

  final _shots = Shots();
  late final _spawn = Every(_spawnEvery[level], first: 2);
  int _kills = 0, _wave = 1;
  double _frozen = 0, _angle = 0;

  double get _base => max(26, w * .07);
  double _laneY(int lane) => h * const [.34, .58, .8][lane];

  @override
  bool get showHearts => false;
  @override
  String get outcome => 'The base was overrun';
  @override
  List<HudItem> get hud => [
        HudItem('base', '$lives/${_hp[level]}'),
        HudItem('wave', '$_wave'),
        HudItem('stopped', '$_kills'),
      ];
  @override
  List<HudItem> get summary => [HudItem('waves', '$_wave')];
  @override
  double urgency(Zombie t) => -t.x;

  @override
  void start() => announce('Wave 1');

  @override
  void update(double dt) {
    _shots.update(dt, effects);
    _frozen = max(0, _frozen - dt);
    _spawn.interval = max(.8, _spawnEvery[level] / (1 + _wave * .08));
    if (_spawn.tick(dt) && live.length < _maxZombies[level]) _spawnZombie();

    for (final z in targets) {
      if (z.done) {
        z.gone += dt * 2.5;
        continue;
      }
      if (_frozen > 0) continue;
      z.x -= z.speed * dt;
      z.walkCycle += dt * 5;
      if (z.x < _base + 34) {
        effects.burst(z.x, z.y, const Color(0xFFFF6E6E));
        retire(z);
        if (z.type == ZombieType.tank && lives! > 1) lives = lives! - 1;
        loseLife();
      }
    }
    targets.removeWhere((z) => z.gone >= 1);
    final aim = locked == null
        ? 0.0
        : atan2(locked!.y - h * .5, locked!.x - _base - 38);
    _angle += (aim - _angle) * min(1, dt * 14);
  }

  void _spawnZombie() {
    final counts = [
      for (var l = 0; l < 3; l++)
        live.where((z) => (z.y - _laneY(l)).abs() < h * .1).length
    ];
    final lane = counts.indexOf(counts.reduce(min));
    final inPlay = live.map((z) => z.word).toList();
    final roll = rng.nextDouble();
    var type = ZombieType.normal;
    if (roll < .07 && _wave >= 2) {
      type = ZombieType.freeze;
    } else if (roll < .12 && _wave >= 3) {
      type = ZombieType.bomb;
    } else if (roll < .22 && _wave >= 2) {
      type = ZombieType.fast;
    } else if (roll < .3 && _wave >= 3) {
      type = ZombieType.tank;
    }
    final word = switch (type) {
      ZombieType.freeze => 'freeze',
      ZombieType.bomb => 'bomb',
      ZombieType.fast => pickWord(_kEasyWords, inPlay),
      ZombieType.tank => pickWord(_kHardWords, inPlay),
      ZombieType.normal => pickWord(_bank[level], inPlay),
    };
    if (inPlay.contains(word)) return;
    final (a, b) = _speeds[level];
    final factor = switch (type) {
      ZombieType.fast => 1.8,
      ZombieType.tank => .5,
      _ => 1.0,
    };
    targets.add(Zombie(
        word,
        w + 40,
        _laneY(lane) + between(-8, 8),
        type,
        between(a, b) * factor * (1 + _wave * .05) * speedX,
        between(0, 2 * pi)));
  }

  @override
  void onLetter(Zombie target) => _shots.fire(
      _base + 38 + cos(_angle) * 28, h * .5 + sin(_angle) * 28, target, target.wordColor,
      last: target.typed == target.word.length);

  @override
  void onComplete(Zombie t) {
    final before = score;
    wordDone(t.word.length * 10);
    effects.label(t.x, t.y - 60, '+${score - before}', t.wordColor);
    _stop();
    if (t.type == ZombieType.freeze) {
      _frozen = 4;
      announce('Frozen for 4 seconds', seconds: 1.2);
    } else if (t.type == ZombieType.bomb) {
      for (final z in live.toList()) {
        if (z.type != ZombieType.normal && z.type != ZombieType.fast) continue;
        retire(z);
        effects.burst(z.x, z.y, z.wordColor);
        score += 5;
        _stop();
      }
    }
  }

  void _stop() {
    _kills++;
    if (_kills % 8 == 0) {
      _wave++;
      announce('Wave $_wave');
    }
  }

  @override
  void paint(Canvas canvas) {
    scenery.paint(
        canvas, size, (c) => GraveyardPainter(w, h).paint(c, size));
    ZombieArt.drawBase(canvas, size,
        baseX: _base, turretAngle: _angle, baseHp: lives!, maxHp: _hp[level]);
    final sorted = targets.toList()..sort((a, b) => a.y.compareTo(b.y));
    for (final z in sorted) {
      canvas.save();
      canvas.translate(z.x, z.y);
      if (z.done) {
        canvas.scale(1 + z.gone * .3, max(.05, 1 - z.gone));
      }
      ZombieArt.drawZombie(canvas, z, .5 + .5 * sin(time * 5));
      canvas.restore();
    }
    if (_frozen > 0) {
      canvas.drawRect(Offset.zero & size,
          Paint()..color = const Color(0xFF66FFEE).withValues(alpha: .08));
    }
    _shots.paint(canvas);
    for (final z in live) {
      if (z != locked) _label(canvas, z);
    }
    if (locked != null) _label(canvas, locked!);
  }

  void _label(Canvas canvas, Zombie z) => drawWord(canvas, z.word, z.typed,
      Offset(z.x, z.y - (z.type == ZombieType.tank ? 62 : 50)),
      accent: z.wordColor, active: z == locked);
}
