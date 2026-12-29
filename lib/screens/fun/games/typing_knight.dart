import 'dart:math';
import 'package:flutter/material.dart';
import '../arcade/arcade_game.dart';
import 'knight_art.dart';

const _kShort = [
  'axe', 'bow', 'foe', 'hit', 'jab', 'rip', 'run', 'war', 'zap', 'arm',
  'bash', 'bite', 'bolt', 'burn', 'cast', 'claw', 'dash', 'doom', 'duel',
  'fall', 'fate', 'fear', 'fire', 'flay', 'flee', 'guard', 'lance', 'noble',
  'quest', 'siege', 'sword', 'valor', 'wrath',
];
const _kMedium = [
  'archer', 'battle', 'charge', 'defend', 'dragon', 'fallen', 'fierce',
  'hammer', 'invade', 'knight', 'mantle', 'pierce', 'rally', 'shield',
  'sunder', 'thrust', 'brave', 'clash', 'crown', 'curse', 'dungeon',
  'forge', 'glory', 'honor', 'tower', 'vanquish', 'armored', 'bastion',
  'cavalry', 'crusade', 'embattle', 'rampart',
];
const _kLong = [
  'barricade', 'battleaxe', 'besiege', 'bloodshed', 'catapult', 'cavalier',
  'champion', 'conquest', 'crumbling', 'defender', 'desperate', 'devastate',
  'eliminate', 'onslaught', 'overwhelm', 'relentless', 'slaughter',
  'vengeance', 'warlord', 'crusader', 'blockade', 'armistice', 'fortified',
  'stronghold',
];
const _kBoss = [
  'the dragon descends',
  'defend the castle',
  'strike down the beast',
  'the kingdom must hold',
  'glory to the last knight',
  'charge with your sword',
];

class TypingKnight extends ArcadeGame with TargetTyping<WordTarget> {
  TypingKnight(super.level) {
    lives = _hp[level];
  }

  static const _hp = [20, 15, 10];
  static const _speedMul = [1.0, 1.4, 1.9];
  static const _fireEvery = [6.0, 4.5, 3.0];
  static const _breathEvery = [5.0, 3.8, 2.6];
  static const _spawnEvery = [2.8, 2.0, 1.3];
  static const _maxEnemies = [4, 6, 8];
  static const _bossAfter = [8, 8, 6];
  late final _bank = switch (level) {
    0 => _kShort,
    1 => [..._kShort, ..._kMedium],
    _ => [..._kMedium, ..._kLong],
  };

  GamePhase _phase = GamePhase.playing;
  late final _spawn = Every(_spawnEvery[level], first: .6);
  late final _fire = Every(_fireEvery[level]);
  late final _breath = Every(_breathEvery[level]);
  final List<Fireball> _bolts = [];
  final List<Arrow> _arrows = [];
  final List<CastleCrack> _cracks = [];
  int _kills = 0, _wave = 1, _untilBoss = 0, _dragons = 0;
  double _phaseTime = 0, _shake = 0;
  double _slash = 0, _slashDir = 1;
  Offset? _knight, _goal;
  Offset _dragon = Offset.zero;
  WordTarget? _boss;

  double get _groundY => h * .72;
  double get _castleX => min(76, w * .095);
  Offset get _post => Offset(_castleX + 55, _groundY - 6);

  @override
  bool get showHearts => false;
  @override
  String get outcome => 'The castle has fallen';
  @override
  List<HudItem> get hud => [
        HudItem('castle', '$lives/${_hp[level]}'),
        HudItem('wave', '$_wave'),
        if (_dragons > 0) HudItem('dragons', '$_dragons'),
      ];
  @override
  List<HudItem> get summary => [HudItem('dragons defeated', '$_dragons')];

  @override
  double urgency(WordTarget t) => t is Fireball ? 1e6 + t.y : -t.x;

  @override
  void start() {
    _untilBoss = _bossAfter[level];
    announce('Defend the castle');
  }

  @override
  void update(double dt) {
    _shake = max(0, _shake - dt * 12);
    _phaseTime += dt;
    switch (_phase) {
      case GamePhase.playing:
        _dragon = Offset(w * .72 + sin(time * .5) * w * .12,
            h * .14 + sin(time * .8) * h * .05);
        if (_untilBoss > 0) {
          if (_spawn.tick(dt)) _spawnEnemy();
          if (_fire.tick(dt)) _spawnFireball();
        } else if (live.isEmpty) {
          _phase = GamePhase.bossEntry;
          _phaseTime = 0;
          announce('The dragon attacks');
        }
      case GamePhase.bossEntry:
        final t = min(1.0, _phaseTime / 2);
        _dragon = Offset.lerp(Offset(w + 80, h * .1), _bossSpot(), t)!;
        if (t >= 1) {
          final phrase = pick(_kBoss);
          final boss = _boss = WordTarget(phrase, _dragon.dx, _dragon.dy);
          targets.add(boss);
          locked = boss;
          _phase = GamePhase.bossFight;
          _phaseTime = 0;
        }
      case GamePhase.bossFight:
        _dragon = _bossSpot();
        if (_breath.tick(dt)) {
          final from = _dragon + const Offset(-110, -20);
          final to = Offset(_castleX + 10, _groundY - 60);
          _bolts.add(Fireball('', from.dx, from.dy, (to.dx - from.dx) / 1.1,
              (to.dy - from.dy) / 1.1));
        }
    }
    _boss?.x = _dragon.dx;
    _boss?.y = _dragon.dy;
    _moveTargets(dt);
    _moveKnight(dt);
  }

  Offset _bossSpot() => Offset(
      max(w * .62, 170) + sin(time * 1.1) * min(40, w * .06),
      h * .2 + sin(time * .9) * 14);

  void _moveTargets(double dt) {
    for (final t in targets) {
      if (t.done) {
        t.gone += dt * 2.6;
        continue;
      }
      if (t is Enemy) {
        t.x -= t.speed * dt;
        t.walkT += dt * 4;
        if (t.type == EnemyType.archer && t.x < w * .7) {
          t.arrowCooldown -= dt;
          if (t.arrowCooldown <= 0) {
            t.arrowCooldown = between(4.5, 6.5);
            // Aimed so that it lands on the castle from any distance.
            final flight = max(.5, (t.x - 20 - _castleX) / 260);
            _arrows.add(Arrow(
                x: t.x - 20, y: t.y - 30, vx: -260, vy: -90 * flight));
          }
        }
        if (t.x < _castleX + 40) {
          retire(t);
          _fallen();
          _damage(switch (t.type) {
            EnemyType.troll => 3,
            EnemyType.armored => 2,
            _ => 1,
          });
        }
      } else if (t is Fireball) {
        _fly(t, dt);
        if (t.y > _groundY + 6) {
          retire(t);
          effects.burst(t.x, _groundY, const Color(0xFFFF6D00));
          _damage(1);
        }
      }
    }
    targets.removeWhere((t) => t.gone >= 1);
    for (final b in _bolts) {
      _fly(b, dt);
      if (b.x < _castleX + 14) {
        b.done = true;
        effects.burst(b.x, b.y, const Color(0xFFFF6D00));
        _damage(1);
      }
    }
    _bolts.removeWhere((b) => b.done);
    for (final a in _arrows) {
      a.x += a.vx * dt;
      a.y += a.vy * dt;
      a.vy += 180 * dt;
      if (a.x < _castleX + 20) {
        a.spent = true;
        _damage(1);
      }
    }
    _arrows.removeWhere((a) => a.spent || a.y > h);
  }

  void _fly(Fireball f, double dt) {
    f.x += f.vx * dt;
    f.y += f.vy * dt;
    f.rot += dt * 4;
  }

  void _moveKnight(double dt) {
    _slash = max(0, _slash - dt * 2.6);
    if (_slash == 0) _goal = null;
    final goal = _goal ?? _post;
    final from = _knight ?? _post;
    _knight = Offset.lerp(from, goal, min(1, dt * 13));
  }

  void _attack(double x, double y, {double strength = .88, double dir = 1}) {
    _goal = Offset(min(x - 30, w - 60), y);
    _slash = strength;
    _slashDir = dir;
  }

  void _damage(int amount) {
    _shake = 8;
    if (_cracks.length < 12) {
      final x = _castleX * rng.nextDouble();
      final y = _groundY - 40 - rng.nextDouble() * 130;
      _cracks.add(CastleCrack(
          Offset(x, y), Offset(x + between(-14, 14), y + between(10, 28))));
    }
    lives = max(1, lives! - amount + 1);
    loseLife();
  }

  void _spawnEnemy() {
    final enemies = live.whereType<Enemy>().length;
    if (enemies >= _maxEnemies[level] || enemies >= _untilBoss) return;
    final r = rng.nextDouble();
    final type = _wave <= 2
        ? (r < .6 ? EnemyType.soldier : EnemyType.archer)
        : _wave <= 4
            ? (r < .4
                ? EnemyType.soldier
                : r < .7
                    ? EnemyType.archer
                    : EnemyType.troll)
            : (r < .3
                ? EnemyType.soldier
                : r < .55
                    ? EnemyType.archer
                    : r < .75
                        ? EnemyType.troll
                        : EnemyType.armored);
    final slow = switch (type) {
      EnemyType.troll => .55,
      EnemyType.armored => .7,
      _ => 1.0,
    };
    targets.add(Enemy(
        pickWord(_bank, live.map((t) => t.word)),
        w + 40,
        _groundY - 20,
        type,
        _speedMul[level] * between(30, 55) * (1 + _wave * .05) * slow * speedX,
        type == EnemyType.armored ? 2 : 1));
  }

  void _spawnFireball() {
    final used = {for (final t in live) t.word[0]};
    final letters = [
      for (final c in 'abcdefghijklmnopqrstuvwxyz'.split(''))
        if (!used.contains(c)) c
    ];
    targets.add(Fireball(pick(letters), between(w * .35, w * .85), h * .1,
        between(-25, 25), between(90, 140) * speedY));
  }

  @override
  void onLetter(WordTarget target) {
    if (target == _boss) {
      _attack(_dragon.dx - 60, _dragon.dy + 20, strength: .65, dir: -1);
      effects.burst(_dragon.dx, _dragon.dy + 20, const Color(0xFFEF5350),
          count: 3);
    } else {
      _attack(target.x, target.y - (target is Enemy ? 2 : 0), dir: target is Fireball ? -1 : 1);
    }
  }

  @override
  void miss() {
    super.miss();
    if (_phase == GamePhase.bossFight) _damage(1);
  }

  @override
  void onBackspace() {
    if (locked != _boss || _boss == null) super.onBackspace();
  }

  /// An enemy is out of the way, by either side.
  void _fallen() => _untilBoss--;

  @override
  void onComplete(WordTarget t) {
    if (t is Enemy) {
      if (--t.hp > 0) {
        // Armour is off: the same word again.
        t.done = false;
        t.typed = 0;
        effects.burst(t.x, t.y - 20, const Color(0xFFCFD8DC));
        return;
      }
      _kills++;
      _fallen();
      _wave = 1 + _kills ~/ 5;
      _reward(
          t,
          switch (t.type) {
            EnemyType.troll => 30,
            EnemyType.armored => 40,
            _ => 10,
          },
          Colors.white);
      effects.burst(t.x, t.y - 20, const Color(0xFFEF9A9A));
    } else if (t is Fireball) {
      _reward(t, 5, const Color(0xFFFFAB40));
      effects.burst(t.x, t.y, const Color(0xFFFF6D00));
    } else {
      _dragons++;
      _reward(t, 200 + _wave * 50, const Color(0xFFFFD700));
      effects.burst(t.x, t.y, const Color(0xFFFFD700), count: 40, speed: 320);
      announce('Dragon defeated');
      t.gone = 1;
      _boss = null;
      _bolts.clear();
      _phase = GamePhase.playing;
      _untilBoss = _bossAfter[level];
    }
  }

  void _reward(WordTarget t, int points, Color color) {
    final before = score;
    wordDone(points);
    effects.label(t.x, t.y - 50, '+${score - before}', color);
  }

  @override
  void paint(Canvas canvas) {
    scenery.paint(
        canvas,
        (size, lives, _cracks.length),
        (c) =>
            CastleScenePainter(1, _cracks, lives!, _hp[level]).paint(c, size));
    CastleScenePainter.drawTorch(canvas, 78, _groundY - 88, time * 8);
    CastleScenePainter.drawTorch(canvas, 78, _groundY - 140, time * 8 + 1.2);
    canvas.save();
    canvas.translate(sin(time * 60) * _shake * .5, cos(time * 50) * _shake * .3);
    final k = _knight ?? _post;
    BattlePainter(
      enemies: targets.whereType<Enemy>().toList(),
      fireballs: [...targets.whereType<Fireball>(), ..._bolts],
      arrows: _arrows,
      knight: KnightState(
          x: k.dx,
          y: k.dy,
          slashT: _slash,
          slashDir: _slashDir,
          idleT: time * 1.8,
          combo: combo),
      dragon: DragonState(
          x: _dragon.dx,
          y: _dragon.dy,
          wingT: time * (_phase == GamePhase.playing ? 3.2 : 6),
          hp: _boss == null ? 100 : 100 * (1 - _boss!.typed / _boss!.word.length),
          breathing: _phase == GamePhase.bossFight && _breath.left < .6,
          phase: _phase),
      groundY: _groundY,
      pulse: .5 + .5 * sin(time * 4),
      castleX: _castleX,
      screenW: w,
    ).paint(canvas, size);
    canvas.restore();
    // Labels of enemies that stand close together go on separate rows.
    final enemies = live.whereType<Enemy>().toList()
      ..sort((a, b) => a.x.compareTo(b.x));
    final rowEnds = <double>[];
    for (final e in enemies) {
      final half = e.word.length * 5.5 * textScale + 14;
      final x = e.x.clamp(half + 4, max(half + 4, w - half - 4)).toDouble();
      var row = rowEnds.indexWhere((end) => end < x - half);
      if (row < 0) {
        row = rowEnds.length;
        rowEnds.add(0);
      }
      rowEnds[row] = x + half;
      drawWord(canvas, e.word, e.typed,
          Offset(e.x, e.y - 58 - row * 32 * textScale),
          accent: const Color(0xFFFFD700), active: e == locked);
    }
    final boss = _boss;
    if (boss != null) {
      drawWord(canvas, boss.word, boss.typed, Offset(w / 2, h * .48),
          accent: const Color(0xFFEF5350), active: true, fontSize: 18);
    }
  }
}
