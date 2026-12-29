import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/keyboard_layout.dart';
import '../../../services/profile_service.dart';
import '../../../services/session_recorder.dart';
import '../../../services/sound_service.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/result_dashboard.dart';
import '../../../widgets/typing_surface.dart';
import 'arcade_game.dart';

/// Everything about a game except its rules.
class ArcadeSpec {
  final String title, tagline;
  final IconData icon;
  final Color accent;
  final List<String> howTo;
  final List<String> levels;

  /// Storage keys for the best score of each level. Do not change them:
  /// players' saved scores live under these names.
  final List<String> scoreKeys;
  final ArcadeGame Function(int level) create;
  final bool dark;

  /// Own look for the menu, game and results, instead of the shared one.
  final ArcadeSkin? skin;

  const ArcadeSpec({
    required this.title,
    required this.tagline,
    required this.icon,
    required this.accent,
    required this.howTo,
    required this.scoreKeys,
    required this.create,
    this.levels = const ['Easy', 'Medium', 'Hard'],
    this.dark = true,
    this.skin,
  });

  static bool get _saves =>
      ProfileService().hasProfile && !ProfileService().isGuest;

  Future<int> bestScore(int level) async {
    if (!_saves) return 0;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt('${ProfileService().keyPrefix}${scoreKeys[level]}') ?? 0;
  }

  Future<void> saveScore(int level, int score) async {
    if (!_saves || score <= await bestScore(level)) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('${ProfileService().keyPrefix}${scoreKeys[level]}', score);
  }
}

/// What a skin can show and do. The shell keeps running the game.
class ArcadeView {
  const ArcadeView({
    required this.game,
    required this.level,
    required this.best,
    required this.newBest,
    required this.paused,
    required this.canvas,
    required this.changes,
    required this.start,
    required this.togglePause,
    required this.toMenu,
    required this.setLevel,
    required this.release,
  });

  /// Null on the menu.
  final ArcadeGame? game;
  final int level, best;
  final bool newBest, paused;

  /// The play area.
  final Widget canvas;

  /// Fires when a number or the current word changes, not on every frame.
  final Listenable changes;
  final VoidCallback start, togglePause, toMenu, release;
  final void Function(int level) setLevel;
}

abstract class ArcadeSkin {
  const ArcadeSkin();
  Widget menu(ArcadeView view);
  Widget play(ArcadeView view);
  Widget results(ArcadeView view);
}

enum _Phase { menu, playing, paused, over }

/// Shared shell: menu, clock, input, live numbers, pause and results.
class ArcadeScreen extends StatefulWidget {
  const ArcadeScreen(this.spec, {super.key, this.embedded = false});
  final ArcadeSpec spec;

  /// Shown inside another page, so without its own back button.
  final bool embedded;

  @override
  State<ArcadeScreen> createState() => _ArcadeScreenState();
}

class _ArcadeScreenState extends State<ArcadeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker = createTicker(_onFrame);
  Duration _last = Duration.zero;

  // A new frame repaints the canvas only; widgets rebuild when _live changes.
  final _frame = ValueNotifier(0);
  final _live = ValueNotifier<_Live?>(null);
  final _hint = ValueNotifier(KeyHint.none);

  _Phase _phase = _Phase.menu;
  int _level = 0;
  int _best = 0;
  bool _newBest = false;
  ArcadeGame? _game;

  ArcadeSpec get _spec => widget.spec;
  bool get _dark => _spec.dark;
  Color get _ink => _dark ? Colors.white : AppTheme.textPrimary;
  Color get _soft => _dark ? const Color(0xFFA9B4D0) : AppTheme.textSecondary;
  Color get _ground => _dark ? const Color(0xFF0E1424) : AppTheme.background;
  Color get _panel => _dark ? const Color(0xFF1A2238) : AppTheme.surface;
  Color get _line => _dark ? const Color(0xFF2C3753) : AppTheme.cardBorder;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadBest();
  }

  @override
  void didUpdateWidget(ArcadeScreen old) {
    super.didUpdateWidget(old);
    _loadBest();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _frame.dispose();
    _live.dispose();
    _hint.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _pause();
  }

  Future<void> _loadBest() async {
    final level = _level;
    final best = await _spec.bestScore(level);
    if (mounted && level == _level && best != _best) setState(() => _best = best);
  }

  void _chooseLevel(int level) {
    if (_phase != _Phase.over) _game?.level = level;
    setState(() {
      _level = level;
      _best = 0;
    });
    _loadBest();
  }

  void _start() {
    final game = _spec.create(_level);
    setState(() {
      _game = game;
      _phase = _Phase.playing;
      _newBest = false;
    });
    _started = false;
    _sync();
    _run();
  }

  /// Games are started on the first frame, once their size is known.
  bool _started = false;

  void _run() {
    _last = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
  }

  void _pause() {
    if (_phase != _Phase.playing) return;
    _ticker.stop();
    setState(() => _phase = _Phase.paused);
  }

  void _resume() {
    if (_phase != _Phase.paused) return;
    setState(() => _phase = _Phase.playing);
    _run();
  }

  void _toMenu() {
    _ticker.stop();
    setState(() {
      _phase = _Phase.menu;
      _game = null;
    });
    _loadBest();
  }

  void _onFrame(Duration now) {
    final game = _game!;
    // Long frames are shortened so a stutter never costs the player a life.
    final dt = min((now - _last).inMicroseconds / 1e6, .05);
    _last = now;
    if (!game.laidOut) {
      _frame.value++;
      return;
    }
    if (!_started) {
      _started = true;
      game.start();
    }
    game.step(dt);
    _frame.value++;
    _sync();
    if (game.over) _finish(game);
  }

  void _sync() {
    final game = _game!;
    _live.value = _Live(
        game.score,
        game.showHearts ? game.lives : null,
        game.hud,
        game.input);
    _hint.value = KeyHint(game.nextChar);
  }

  void _finish(ArcadeGame game) {
    _ticker.stop();
    _newBest = game.score > 0 && _best > 0 && game.score > _best;
    setState(() => _phase = _Phase.over);
    SoundService().playLevelComplete();
    _spec.saveScore(_level, game.score);
    // Very short games say nothing about typing speed.
    if (game.time >= 10 && game.words > 0) {
      SessionRecorder.recordNumbers(
        'game',
        wpm: game.wpm.round(),
        accuracy: game.accuracy,
        words: game.words,
        seconds: game.time.round(),
      );
    }
  }

  void _onChar(String c) {
    if (_phase != _Phase.playing || !_started) return;
    _game!.onChar(c == '\n' ? ' ' : c);
    _sync();
  }

  void _onEnter() {
    if (_phase == _Phase.menu || _phase == _Phase.over) _start();
    if (_phase == _Phase.paused) _resume();
  }

  void _onEscape() {
    switch (_phase) {
      case _Phase.playing:
        _pause();
      case _Phase.paused:
        _resume();
      case _Phase.menu || _Phase.over:
        if (!widget.embedded) Navigator.maybePop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final playing = _phase == _Phase.playing;
    final skin = _spec.skin;
    final body = TypingSurface(
      onChar: _onChar,
      onBackspace: () => _game?.onBackspace(),
      onEnter: playing ? null : _onEnter,
      onTab: _phase == _Phase.over ? _start : null,
      onEscape: _onEscape,
      hint: _hint,
      enabled: playing,
      dark: _dark,
      child: switch (_phase) {
        _Phase.menu when skin != null => skin.menu(_view()),
        _Phase.over when skin != null => skin.results(_view()),
        _ when skin != null => skin.play(_view()),
        _Phase.menu => _menu(),
        _Phase.over => _results(),
        _ => _play(),
      },
    );
    if (widget.embedded) return ColoredBox(color: _ground, child: body);
    return Theme(
      data: _dark ? ThemeData.dark(useMaterial3: true) : Theme.of(context),
      child: PopScope(
        canPop: _phase == _Phase.menu || _phase == _Phase.over,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _phase == _Phase.paused ? _toMenu() : _pause();
        },
        child: Scaffold(
          backgroundColor: _ground,
          body: SafeArea(bottom: false, child: body),
        ),
      ),
    );
  }

  Widget _canvas(ArcadeGame game) => RepaintBoundary(
        child: ClipRect(
          child: CustomPaint(
              painter: _GamePainter(game, _frame),
              child: const SizedBox.expand()),
        ),
      );

  ArcadeView _view() {
    final game = _game;
    return ArcadeView(
      game: game,
      level: _level,
      best: max(_best, _phase == _Phase.over ? game!.score : 0),
      newBest: _phase == _Phase.over && game!.score > 0 && game.score >= _best,
      paused: _phase == _Phase.paused,
      canvas: game == null ? const SizedBox() : _canvas(game),
      changes: _live,
      start: _start,
      togglePause: _phase == _Phase.paused ? _resume : _pause,
      toMenu: _toMenu,
      setLevel: _chooseLevel,
      release: () {
        game?.release();
        if (game != null) _sync();
      },
    );
  }

  // ── Playing ─────────────────────────────────────────────────────────────

  Widget _play() => Column(children: [
        Container(
          height: 50,
          padding: const EdgeInsets.only(left: 14, right: 4),
          decoration: BoxDecoration(
              color: _panel, border: Border(bottom: BorderSide(color: _line))),
          child: Row(children: [
            Expanded(
              child: ValueListenableBuilder(
                valueListenable: _live,
                builder: (_, live, _) => SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    _number('score', '${live!.score}'),
                    if (live.lives != null) ...[
                      Semantics(
                        label: '${live.lives} lives left',
                        child: Row(children: [
                          for (var i = 0; i < max(3, live.lives!); i++)
                            Icon(
                                i < live.lives!
                                    ? Icons.favorite_rounded
                                    : Icons.favorite_border_rounded,
                                size: 16,
                                color: i < live.lives!
                                    ? const Color(0xFFFF6B6B)
                                    : _soft),
                        ]),
                      ),
                      const SizedBox(width: 18),
                    ],
                    for (final item in live.hud) _number(item.label, item.value),
                  ]),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Pause (Esc)',
              onPressed: _phase == _Phase.playing ? _pause : _resume,
              icon: Icon(
                  _phase == _Phase.playing
                      ? Icons.pause_rounded
                      : Icons.play_arrow_rounded,
                  color: _ink),
            ),
          ]),
        ),
        Expanded(
          child: Stack(fit: StackFit.expand, children: [
            _canvas(_game!),
            if (_phase == _Phase.paused) _pausePanel(),
          ]),
        ),
      ]);

  Widget _number(String label, String value) => Padding(
        padding: const EdgeInsets.only(right: 18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value,
                style: AppTheme.mono(16, color: _ink)
                    .copyWith(fontWeight: FontWeight.w600, height: 1.15)),
            Text(label,
                style: AppTheme.body(11, color: _soft).copyWith(height: 1.15)),
          ],
        ),
      );

  Widget _pausePanel() => ColoredBox(
        color: _ground.withValues(alpha: .88),
        child: Center(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Paused', style: AppTheme.heading(24, color: _ink)),
              const SizedBox(height: 18),
              _primary('Resume', Icons.play_arrow_rounded, _resume),
              const SizedBox(height: 10),
              TextButton(
                onPressed: _toMenu,
                child: Text('End game', style: AppTheme.body(14, color: _soft)),
              ),
            ]),
          ),
        ),
      );

  // ── Menu ────────────────────────────────────────────────────────────────

  Widget _menu() => Stack(children: [
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 52, 22, 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: _spec.accent.withValues(alpha: .18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(_spec.icon, size: 30, color: _spec.accent),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(_spec.title, style: AppTheme.heading(28, color: _ink)),
                  const SizedBox(height: 4),
                  Text(_spec.tagline,
                      style: AppTheme.body(15, color: _soft)
                          .copyWith(height: 1.45)),
                  const SizedBox(height: 20),
                  for (final line in _spec.howTo)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 7, right: 10),
                            child: Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                    color: _spec.accent,
                                    shape: BoxShape.circle)),
                          ),
                          Expanded(
                            child: Text(line,
                                style: AppTheme.body(14, color: _ink)
                                    .copyWith(height: 1.45)),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 14),
                  Row(children: [
                    for (var i = 0; i < 3; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(child: _levelButton(i)),
                    ],
                  ]),
                  if (_best > 0) ...[
                    const SizedBox(height: 12),
                    Text('Best score  $_best',
                        style: AppTheme.body(14,
                            color: _ink, weight: FontWeight.w600)),
                  ],
                  const SizedBox(height: 18),
                  _primary('Start', Icons.play_arrow_rounded, _start),
                ],
              ),
            ),
          ),
        ),
        if (!widget.embedded)
          Positioned(
            top: 4,
            left: 4,
            child: IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.maybePop(context),
              icon: Icon(Icons.arrow_back_rounded, color: _ink),
            ),
          ),
      ]);

  Widget _levelButton(int i) {
    final on = i == _level;
    return Semantics(
      selected: on,
      button: true,
      child: Material(
        color: on ? _spec.accent.withValues(alpha: .2) : _panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: on ? _spec.accent : _line, width: on ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _chooseLevel(i),
          child: SizedBox(
            height: 46,
            child: Center(
              child: Text(_spec.levels[i],
                  style: AppTheme.body(14,
                      color: _ink,
                      weight: on ? FontWeight.w700 : FontWeight.w500)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _primary(String label, IconData icon, VoidCallback onTap) =>
      FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon),
        label: Text(label),
        style: FilledButton.styleFrom(
          backgroundColor: AppTheme.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(180, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: AppTheme.body(15, weight: FontWeight.w600),
        ),
      );

  // ── Results ─────────────────────────────────────────────────────────────

  Widget _results() {
    final g = _game!;
    final best = max(_best, g.score);
    return ColoredBox(
      color: AppTheme.background,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Theme(
              data: AppTheme.theme,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(g.outcome, style: AppTheme.heading(22)),
                  Text('${_spec.title}, ${_spec.levels[_level].toLowerCase()}',
                      style: AppTheme.body(14, color: AppTheme.textSecondary)),
                  const SizedBox(height: 18),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      flex: 3,
                      child: BigStat(
                          label: 'score',
                          value: '${g.score}',
                          badge: _newBest ? 'New best score' : null),
                    ),
                    Expanded(
                      flex: 2,
                      child: BigStat(
                          label: 'wpm',
                          value: '${g.wpm.round()}',
                          hint: g.wpm.toStringAsFixed(2)),
                    ),
                  ]),
                  const SizedBox(height: 22),
                  StatGrid(stats: [
                    ('accuracy', '${g.accuracy.floor()}%', null),
                    ('words', '${g.words}', null),
                    ('best streak', '${g.maxCombo}', 'Words without a mistake'),
                    ('time', '${g.time.round()}s', null),
                    for (final s in g.summary) (s.label, s.value, null),
                    if (best > 0) ('best score', '$best', null),
                  ]),
                  const SizedBox(height: 28),
                  ResultActions(actions: [
                    ResultAction('Play again', Icons.refresh_rounded, _start,
                        primary: true, shortcut: 'Tab'),
                    ResultAction('Change level', Icons.tune_rounded, _toMenu),
                    if (!widget.embedded)
                      ResultAction('All games', Icons.grid_view_rounded,
                          () => Navigator.maybePop(context)),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Live {
  final int score;
  final int? lives;
  final List<HudItem> hud;
  final String input;
  const _Live(this.score, this.lives, this.hud, this.input);
  @override
  bool operator ==(Object other) =>
      other is _Live &&
      other.score == score &&
      other.lives == lives &&
      other.input == input &&
      listEquals(other.hud, hud);
  @override
  int get hashCode => Object.hash(score, lives, input, Object.hashAll(hud));
}

class _GamePainter extends CustomPainter {
  _GamePainter(this.game, Listenable frame) : super(repaint: frame);
  final ArcadeGame game;

  @override
  void paint(Canvas canvas, Size size) {
    // Games are laid out for a reasonable height and shrunk to fit phones,
    // where the keyboard takes half the screen.
    final scale = (size.height / 460).clamp(.5, 1.0);
    game
      ..size = size / scale
      ..textScale = 1 / scale
      ..laidOut = true;
    canvas.save();
    canvas.scale(scale);
    game.render(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GamePainter old) => old.game != game;
}
