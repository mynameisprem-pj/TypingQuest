import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/keyboard_layout.dart';
import '../../core/typing_engine.dart';
import '../../models/game_models.dart';
import '../../services/achievements_service.dart';
import '../../services/lan_service.dart';
import '../../services/session_recorder.dart';
import '../../services/sound_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/result_dashboard.dart';
import '../../widgets/typing_session_view.dart';
import '../../widgets/typing_surface.dart';
import '../../widgets/typing_text.dart';

class RaceScreen extends StatefulWidget {
  final bool isHost;
  final String playerName, raceText;
  final LanHostService? hostService;
  final LanClientService? clientService;
  final bool timedMode;
  final int timeLimitSeconds;
  final int? startAtMs;
  final List<LanPlayer> initialPlayers;

  const RaceScreen({
    super.key,
    required this.isHost,
    required this.playerName,
    required this.raceText,
    this.hostService,
    this.clientService,
    this.timedMode = false,
    this.timeLimitSeconds = 60,
    this.startAtMs,
    this.initialPlayers = const [],
  });

  @override
  State<RaceScreen> createState() => _RaceScreenState();
}

class _RaceScreenState extends State<RaceScreen> {
  // Wrong keys do not move on, so every player types the same characters.
  late final TypingEngine _engine =
      TypingEngine.fromText(widget.raceText, stopOnError: true);
  late final _textWords = List.of(_engine.words);
  final _hint = ValueNotifier(KeyHint.none);
  final _tick = ValueNotifier(0);

  late List<LanPlayer> _players = List.of(widget.initialPlayers);
  late LanRacePhase _phase = widget.startAtMs == null
      ? LanRacePhase.racing
      : LanRacePhase.countdown;
  TypingResult? _result;
  bool _allDone = false, _cleanedUp = false;
  Timer? _uiTimer, _progressTimer;

  bool get _timed => widget.timedMode;
  int get _limitMs => widget.timeLimitSeconds * 1000;
  int get _wpm => (_result?.wpm ?? _engine.liveWpm).round();
  int get _words =>
      _engine.wordIndex +
      (_engine.finished && _engine.currentTyped == _engine.currentTarget
          ? 1
          : 0);

  int get _countdownSeconds {
    final left = (widget.startAtMs ?? 0) - DateTime.now().millisecondsSinceEpoch;
    return (left.clamp(0, 60000) / 1000).ceil();
  }

  @override
  void initState() {
    super.initState();
    _textWords; // copy the text before timed mode extends it
    _engine.addListener(_onEngine);
    _onEngine();
    if (_phase == LanRacePhase.racing) _engine.begin();

    _uiTimer = Timer.periodic(const Duration(milliseconds: 100), (_) => _onTick());
    _progressTimer = Timer.periodic(
        const Duration(milliseconds: 250), (_) => _sendProgress());

    void onPlayers(List<LanPlayer> p) {
      if (mounted) setState(() => _players = p);
    }

    void onComplete(List<LanPlayer> p) {
      if (!mounted) return;
      _players = p;
      _markComplete();
    }

    if (widget.isHost) {
      widget.hostService
        ?..onPlayersChanged = onPlayers
        ..onPhaseChanged = _onPhase
        ..onRaceComplete = onComplete;
    } else {
      widget.clientService
        ?..onPlayersChanged = onPlayers
        ..onPhaseChanged = _onPhase
        ..onRaceComplete = onComplete;
    }
  }

  @override
  void dispose() {
    _stopTimers();
    _engine.dispose();
    _hint.dispose();
    _tick.dispose();
    _cleanupNetwork();
    super.dispose();
  }

  void _stopTimers() {
    _uiTimer?.cancel();
    _progressTimer?.cancel();
  }

  Future<void> _cleanupNetwork() async {
    if (_cleanedUp) return;
    _cleanedUp = true;
    await (widget.isHost
        ? widget.hostService?.dispose()
        : widget.clientService?.dispose());
  }

  Future<void> _leave() async {
    await _cleanupNetwork();
    if (mounted) Navigator.pop(context);
  }

  void _onTick() {
    if (_phase == LanRacePhase.countdown && _countdownSeconds == 0) {
      _onPhase(LanRacePhase.racing);
    }
    if (_timed && !_engine.finished && _engine.elapsedMs >= _limitMs) {
      _engine.finish(atMs: _limitMs);
    }
    _tick.value++;
  }

  void _onPhase(LanRacePhase phase) {
    if (!mounted) return;
    setState(() => _phase = phase);
    if (phase == LanRacePhase.racing) _engine.begin();
    if (phase == LanRacePhase.results) _markComplete();
  }

  void _onEngine() {
    _hint.value = KeyHint(_engine.nextChar, wrong: _engine.lastWasWrong);
    if (_timed && !_engine.finished && _engine.wordsLeft < 40) {
      _engine.addWords(_textWords);
    }
    if (_engine.finished && _result == null) _onOwnFinish();
  }

  void _onOwnFinish() {
    final r = _result = _engine.result();
    _progressTimer?.cancel();
    _sendProgress(force: true);
    if (!_timed && !_allDone) {
      final at = DateTime.now().millisecondsSinceEpoch;
      final ms = (r.seconds * 1000).round();
      if (widget.isHost) {
        widget.hostService?.hostFinished(
            finishClientTimestampMs: at,
            finishElapsedMs: ms,
            wpm: _wpm,
            wordsTyped: _words);
      } else {
        widget.clientService?.sendFinished(
            finishClientTimestampMs: at,
            finishElapsedMs: ms,
            wpm: _wpm,
            wordsTyped: _words);
      }
    }
    SoundService().playLevelComplete();
    SessionRecorder.record('lan', r);
    if (mounted) setState(() {});
  }

  void _markComplete() {
    if (_allDone || !mounted) return;
    _allDone = true;
    _phase = LanRacePhase.results;
    _stopTimers();
    if (!_engine.finished) _engine.finish();
    final first = _sorted.firstOrNull;
    if (first?.name == widget.playerName && _players.length > 1) {
      AchievementsService().unlock('lan_win');
    }
    setState(() {});
  }

  void _sendProgress({bool force = false}) {
    if (!force && (_engine.finished || _phase != LanRacePhase.racing)) return;
    final progress = _engine.progress;
    if (widget.isHost) {
      widget.hostService?.updateHostProgress(progress, _wpm, wordsTyped: _words);
    } else {
      widget.clientService?.sendProgress(progress, _wpm,
          wordsTyped: _words, force: force);
    }
  }

  void _onChar(String c) {
    switch (_engine.typeChar(c)) {
      case KeyOutcome.correct:
        SoundService().playKeyClick();
      case KeyOutcome.wrong:
        SoundService().playError();
      case KeyOutcome.ignored:
    }
  }

  List<LanPlayer> get _sorted => List.of(_players)
    ..sort((a, b) => _timed
        ? b.wordsTyped.compareTo(a.wordsTyped)
        : _allDone
            ? (a.rank ?? 999).compareTo(b.rank ?? 999)
            : b.progress.compareTo(a.progress));

  // ── Build ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppTheme.background,
        appBar: PageBar(
          'LAN race',
          subtitle: _timed
              ? '${widget.timeLimitSeconds} seconds, most words wins'
              : 'First to finish wins',
          onBack: _leave,
        ),
        body: SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            final wide = box.maxWidth >= 860;
            final main = _result == null ? _race(wide) : _results(wide);
            return Stack(children: [
              Row(children: [
                Expanded(child: main),
                if (wide)
                  SizedBox(
                    width: 270,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        color: AppTheme.surface,
                        border:
                            Border(left: BorderSide(color: AppTheme.cardBorder)),
                      ),
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Text('Standings', style: AppTheme.heading(15)),
                          const SizedBox(height: 10),
                          ..._standings(),
                        ],
                      ),
                    ),
                  ),
              ]),
              if (_phase == LanRacePhase.countdown) _countdown(),
            ]);
          }),
        ),
      );

  Widget _race(bool wide) => TypingSurface(
        onChar: _onChar,
        onBackspace: _engine.backspace,
        enabled: _phase == LanRacePhase.racing,
        hint: _hint,
        child: Column(children: [
          if (!wide)
            SizedBox(
              height: 58,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(8),
                children: [
                  for (final (i, p) in _sorted.indexed)
                    Container(
                      width: 150,
                      margin: const EdgeInsets.only(right: 8),
                      child: _player(i, p, compact: true),
                    ),
                ],
              ),
            ),
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              final compact = box.maxWidth < 600;
              final font = compact ? 21.0 : 26.0;
              return Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                      horizontal: compact ? 18 : 36, vertical: 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ListenableBuilder(
                        listenable: _tick,
                        builder: (_, _) {
                          final left = ((_limitMs - _engine.elapsedMs) / 1000)
                              .ceil()
                              .clamp(0, widget.timeLimitSeconds);
                          return Row(children: [
                            LiveStat(
                                label: _timed ? 'left' : 'seconds',
                                value: _timed
                                    ? '$left'
                                    : '${_engine.elapsedMs ~/ 1000}',
                                color: _timed && left <= 10
                                    ? AppTheme.error
                                    : AppTheme.primary),
                            LiveStat(label: 'wpm', value: '$_wpm'),
                            LiveStat(label: 'words', value: '$_words'),
                          ]);
                        },
                      ),
                      const SizedBox(height: 10),
                      TypingText(
                        engine: _engine,
                        fontSize: font,
                        maxLines: ((box.maxHeight - 90) / (font * 1.65))
                            .floor()
                            .clamp(1, 5),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
        ]),
      );

  Widget _results(bool wide) {
    final winner = _sorted.firstOrNull;
    final won = winner?.name == widget.playerName;
    final waiting = !_allDone && !_timed;
    return Column(children: [
      if (waiting) const LinearProgressIndicator(minHeight: 3),
      Expanded(
        child: ResultDashboard(
          result: _result!,
          testType: _timed ? 'race ${widget.timeLimitSeconds}' : 'race',
          verdict: ResultVerdict(
            waiting
                ? 'You finished. Waiting for the other players'
                : won
                    ? 'You won the race'
                    : '${winner?.name ?? 'Another player'} won the race',
            passed: waiting || won,
          ),
          actions: [
            ResultAction('Leave race', Icons.logout_rounded, _leave,
                primary: true),
          ],
        ),
      ),
      if (!wide)
        Container(
          constraints: const BoxConstraints(maxHeight: 220),
          decoration: const BoxDecoration(
            color: AppTheme.surface,
            border: Border(top: BorderSide(color: AppTheme.cardBorder)),
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(14),
            children: _standings(),
          ),
        ),
    ]);
  }

  Widget _countdown() => Positioned.fill(
        child: ColoredBox(
          color: const Color(0xD9141A2C),
          child: Center(
            child: ListenableBuilder(
              listenable: _tick,
              builder: (_, _) => Column(mainAxisSize: MainAxisSize.min, children: [
                Text('$_countdownSeconds',
                    style: AppTheme.mono(110, color: Colors.white)
                        .copyWith(fontWeight: FontWeight.w600, height: 1)),
                const SizedBox(height: 8),
                Text('Race starting',
                    style: AppTheme.body(17, color: Colors.white)),
              ]),
            ),
          ),
        ),
      );

  List<Widget> _standings() => [
        if (_players.isEmpty)
          Text('Waiting for player data',
              style: AppTheme.body(13, color: AppTheme.textSecondary)),
        for (final (i, p) in _sorted.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _player(i, p),
          ),
      ];

  Widget _player(int i, LanPlayer p, {bool compact = false}) {
    final me = p.name == widget.playerName;
    final lost = p.dnf || p.disconnected;
    final most = _players.fold(1, (m, p) => p.wordsTyped > m ? p.wordsTyped : m);
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: compact ? 5 : 10),
      decoration: BoxDecoration(
        color: me ? AppTheme.primaryLight : AppTheme.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
            color: me ? AppTheme.primaryDim : AppTheme.cardBorder),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text('${i + 1}. ${p.name}${me ? ' (you)' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.body(13,
                      weight: me ? FontWeight.w600 : FontWeight.normal)),
            ),
            Text(
                lost
                    ? 'left'
                    : _timed
                        ? '${p.wordsTyped} words'
                        : '${p.wpm} wpm',
                style: AppTheme.body(12, color: AppTheme.textSecondary)),
          ]),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: _timed ? p.wordsTyped / most : p.progress.clamp(0, 1),
              minHeight: 4,
              backgroundColor: AppTheme.cardBorder,
              valueColor: AlwaysStoppedAnimation(
                  p.finished ? AppTheme.success : AppTheme.primary),
            ),
          ),
        ],
      ),
    );
  }
}
