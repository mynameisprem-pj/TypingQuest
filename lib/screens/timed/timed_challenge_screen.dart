import 'package:flutter/material.dart';
import '../../core/typing_engine.dart';
import '../../data/word_bank.dart';
import '../../services/session_recorder.dart';
import '../../services/sound_service.dart';
import '../../services/stats_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/result_dashboard.dart';
import '../../widgets/typing_session_view.dart';
import '../../widgets/typing_surface.dart';
import 'custom_time_dialog.dart';

class TimedChallengeScreen extends StatefulWidget {
  final int initialDuration;
  const TimedChallengeScreen({super.key, this.initialDuration = 60});

  @override
  State<TimedChallengeScreen> createState() => _TimedChallengeScreenState();
}

class _TimedChallengeScreenState extends State<TimedChallengeScreen> {
  static const _presets = [15, 30, 60, 120, 300];

  late int _duration = widget.initialDuration;
  TypingEngine _engine = TypingEngine(words: randomWords(80));
  TypingResult? _result;
  int _previousBest = 0;
  bool _best = false;

  void _restart([int? duration]) => setState(() {
        _duration = duration ?? _duration;
        _engine = TypingEngine(words: randomWords(80));
        _result = null;
      });

  Future<void> _onFinished(TypingResult r, {required bool timedOut}) async {
    _previousBest = StatsService().getBestWpm();
    _best = _previousBest > 0 && r.wpm.round() > _previousBest;
    setState(() => _result = r);
    SoundService().playLevelComplete();
    await SessionRecorder.record('timed', r);
  }

  Future<void> _pickCustom() => showDialog<void>(
        context: context,
        builder: (_) => CustomTimeDialog(
          initialMinutes: _duration ~/ 60,
          initialSeconds: _duration % 60,
          onConfirm: (m, s) {
            if (m * 60 + s >= 10) _restart(m * 60 + s);
          },
        ),
      );

  static String _name(int s) => s < 60
      ? '${s}s'
      : s % 60 == 0
          ? '${s ~/ 60}m'
          : '${s ~/ 60}m ${s % 60}s';

  Widget _durations() => ListenableBuilder(
        listenable: _engine,
        builder: (_, child) => IgnorePointer(
          ignoring: _engine.started,
          child: AnimatedOpacity(
            opacity: _engine.started ? .25 : 1,
            duration: const Duration(milliseconds: 200),
            child: child,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final d in _presets) _chip(_name(d), d == _duration, () => _restart(d)),
            _chip(_presets.contains(_duration) ? 'Custom' : _name(_duration),
                !_presets.contains(_duration), _pickCustom),
          ]),
        ),
      );

  Widget _chip(String text, bool selected, VoidCallback onTap) => ChoiceChip(
        label: Text(text),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => onTap(),
        labelStyle: AppTheme.body(13,
            color: selected ? Colors.white : AppTheme.textPrimary,
            weight: FontWeight.w600),
        selectedColor: AppTheme.primary,
        backgroundColor: AppTheme.surface,
        side: BorderSide(
            color: selected ? AppTheme.primary : AppTheme.cardBorder),
      );

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: PageBar('Timed test', subtitle: '${_name(_duration)} of common words'),
      body: SafeArea(
        child: result == null
            ? TypingSessionView(
                engine: _engine,
                limit: Duration(seconds: _duration),
                header: _durations(),
                maxLines: 4,
                showProgress: false,
                refill: () => randomWords(60),
                onFinished: _onFinished,
                onRestart: _restart,
                onExit: () => Navigator.maybePop(context),
              )
            : TypingSurface(
                enabled: false,
                onChar: (_) {},
                onBackspace: () {},
                onTab: _restart,
                onEnter: _restart,
                onEscape: () => Navigator.maybePop(context),
                child: ResultDashboard(
                  result: result,
                  testType: 'time $_duration',
                  personalBest: _best,
                  previousBest: _previousBest,
                  actions: [
                    ResultAction('Next test', Icons.arrow_forward_rounded, _restart,
                        primary: true, shortcut: 'Tab'),
                    ResultAction('Back', Icons.arrow_back_rounded,
                        () => Navigator.maybePop(context)),
                  ],
                ),
              ),
      ),
    );
  }
}
