import 'package:flutter/material.dart';
import '../../core/typing_engine.dart';
import '../../data/typing_content.dart';
import '../../models/game_models.dart';
import '../../services/progress_service.dart';
import '../../services/session_recorder.dart';
import '../../services/sound_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/result_dashboard.dart';
import '../../widgets/typing_session_view.dart';
import '../../widgets/typing_surface.dart';

class TypingScreen extends StatefulWidget {
  final Difficulty difficulty;
  final int level;

  const TypingScreen({
    super.key,
    required this.difficulty,
    required this.level,
  });

  /// Below this a level does not count, however fast it was typed.
  static const minAccuracy = 75.0;

  @override
  State<TypingScreen> createState() => _TypingScreenState();
}

class _TypingScreenState extends State<TypingScreen> {
  late int _level = widget.level;
  late TypingEngine _engine = _newEngine();
  TypingResult? _result;
  ResultVerdict? _verdict;
  int? _stars;
  int _previousBest = 0;
  bool _best = false;

  Difficulty get _difficulty => widget.difficulty;
  bool get _hasNext => (_verdict?.passed ?? false) && _level < 100;

  TypingEngine _newEngine() =>
      TypingEngine.fromText(TypingContent.getText(_difficulty, _level));

  KeyGuide get _guide {
    if (_difficulty != Difficulty.beginner || _level > 70) return KeyGuide.none;
    return _level <= 50 ? KeyGuide.hands : KeyGuide.keys;
  }

  void _start(int level) => setState(() {
        _level = level;
        _engine = _newEngine();
        _result = null;
      });

  Future<void> _onFinished(TypingResult r, {required bool timedOut}) async {
    final wpm = r.wpm.round();
    final target = TypingContent.targetWpm(_difficulty, _level);
    final passed = !timedOut && r.accuracy >= TypingScreen.minAccuracy;
    final progress = ProgressService();
    _previousBest = progress.getBestWpm(_difficulty, _level);
    _best = passed && _previousBest > 0 && wpm > _previousBest;
    _stars = passed ? LevelResult.calculateStars(r.accuracy, wpm, target) : null;
    _verdict = passed
        ? ResultVerdict('Level $_level complete', passed: true)
        : ResultVerdict(
            timedOut
                ? 'Time ran out at ${(_engine.textProgress * 100).floor()}% of the text'
                : 'Accuracy must reach ${TypingScreen.minAccuracy.round()}% to pass',
            passed: false);
    setState(() => _result = r);

    if (passed) {
      SoundService().playLevelComplete();
      await progress.saveResult(
        _difficulty,
        _level,
        LevelResult(
          wpm: wpm,
          accuracy: r.accuracy,
          stars: _stars!,
          timeTaken: Duration(milliseconds: (r.seconds * 1000).round()),
        ),
      );
    }
    await SessionRecorder.record('solo', r);
  }

  @override
  Widget build(BuildContext context) {
    final limit = TypingContent.timeLimitSeconds(_difficulty, _level);
    final target = TypingContent.targetWpm(_difficulty, _level);
    final result = _result;
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: PageBar('Level $_level',
          subtitle: '${_difficulty.label}  ·  target $target wpm  ·  ${limit}s'),
      body: SafeArea(
        child: result == null
            ? TypingSessionView(
                engine: _engine,
                limit: Duration(seconds: limit),
                guide: _guide,
                onFinished: _onFinished,
                onRestart: () => _start(_level),
                onExit: () => Navigator.maybePop(context),
              )
            : TypingSurface(
                enabled: false,
                onChar: (_) {},
                onBackspace: () {},
                onTab: () => _start(_level),
                onEnter: () => _start(_hasNext ? _level + 1 : _level),
                onEscape: () => Navigator.maybePop(context),
                child: ResultDashboard(
                  result: result,
                  testType: '${_difficulty.label.toLowerCase()} $_level',
                  verdict: _verdict,
                  stars: _stars,
                  personalBest: _best,
                  previousBest: _previousBest,
                  actions: [
                    if (_hasNext)
                      ResultAction('Next level', Icons.arrow_forward_rounded,
                          () => _start(_level + 1),
                          primary: true, shortcut: 'Enter'),
                    ResultAction('Try again', Icons.refresh_rounded,
                        () => _start(_level),
                        primary: !_hasNext, shortcut: 'Tab'),
                    ResultAction('All levels', Icons.grid_view_rounded,
                        () => Navigator.maybePop(context)),
                  ],
                ),
              ),
      ),
    );
  }
}
