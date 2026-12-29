import 'dart:async';
import 'package:flutter/material.dart';
import '../core/keyboard_layout.dart';
import '../core/typing_engine.dart';
import '../services/sound_service.dart';
import '../theme/app_theme.dart';
import 'typing_surface.dart';
import 'typing_text.dart';

/// A running typing test: live numbers, text, input and timing.
///
/// Give it a new [engine] to start over.
class TypingSessionView extends StatefulWidget {
  const TypingSessionView({
    super.key,
    required this.engine,
    required this.onFinished,
    this.limit,
    this.guide = KeyGuide.none,
    this.header,
    this.onRestart,
    this.onExit,
    this.refill,
    this.maxLines = 5,
    this.showProgress = true,
  });

  final TypingEngine engine;

  /// Called once, when the text is complete or [limit] is reached.
  final void Function(TypingResult result, {required bool timedOut}) onFinished;
  final Duration? limit;
  final KeyGuide guide;
  final Widget? header;
  final VoidCallback? onRestart, onExit;

  /// Supplies more words for open-ended tests.
  final Iterable<String> Function()? refill;
  final int maxLines;
  final bool showProgress;

  @override
  State<TypingSessionView> createState() => _TypingSessionViewState();
}

class _TypingSessionViewState extends State<TypingSessionView> {
  final _hint = ValueNotifier(KeyHint.none);
  final _tick = ValueNotifier(0);
  Timer? _ticker, _limit;
  bool _reported = false;

  TypingEngine get _e => widget.engine;

  @override
  void initState() {
    super.initState();
    _e.addListener(_onEngine);
    _onEngine();
  }

  @override
  void didUpdateWidget(TypingSessionView old) {
    super.didUpdateWidget(old);
    if (old.engine != _e) {
      old.engine.removeListener(_onEngine);
      _stopTimers();
      _reported = false;
      _e.addListener(_onEngine);
      // The hint drives sibling widgets, so wait until this build is over.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _onEngine();
      });
    }
  }

  @override
  void dispose() {
    _e.removeListener(_onEngine);
    _stopTimers();
    _hint.dispose();
    _tick.dispose();
    super.dispose();
  }

  void _stopTimers() {
    _ticker?.cancel();
    _limit?.cancel();
    _ticker = _limit = null;
  }

  void _onEngine() {
    _hint.value = KeyHint(_e.nextChar, wrong: _e.stopOnError && _e.lastWasWrong);
    if (_e.started && _ticker == null && !_e.finished) {
      _ticker = Timer.periodic(
          const Duration(milliseconds: 250), (_) => _tick.value++);
      final limit = widget.limit;
      if (limit != null) {
        _limit = Timer(
            limit, () => _e.finish(atMs: limit.inMilliseconds));
      }
    }
    if (_e.finished && !_reported) {
      _reported = true;
      final timedOut = widget.limit != null &&
          _e.elapsedMs >= widget.limit!.inMilliseconds;
      _stopTimers();
      final result = _e.result();
      // Let the last keystroke paint before the page changes.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onFinished(result, timedOut: timedOut);
      });
      WidgetsBinding.instance.scheduleFrame();
    }
    final refill = widget.refill;
    if (refill != null && !_e.finished && _e.wordsLeft < 40) {
      _e.addWords(refill());
    }
  }

  void _onChar(String c) {
    switch (_e.typeChar(c)) {
      case KeyOutcome.correct:
        SoundService().playKeyClick();
      case KeyOutcome.wrong:
        SoundService().playError();
      case KeyOutcome.ignored:
    }
  }

  String _clock() {
    final limit = widget.limit;
    final ms = _e.elapsedMs;
    final s = limit == null
        ? ms ~/ 1000
        : ((limit.inMilliseconds - ms) / 1000).ceil().clamp(0, limit.inSeconds);
    return s >= 60 ? '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}' : '$s';
  }

  Widget _live() => ListenableBuilder(
        listenable: _tick,
        builder: (_, _) {
          final limit = widget.limit;
          final low = limit != null &&
              limit.inMilliseconds - _e.elapsedMs <= 10000 &&
              _e.started;
          return Row(children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(children: [
            LiveStat(
                label: limit == null ? 'seconds' : 'left',
                value: _clock(),
                color: low ? AppTheme.error : AppTheme.primary),
            LiveStat(label: 'wpm', value: '${_e.liveWpm.round()}'),
            LiveStat(label: 'accuracy', value: '${_e.accuracy.floor()}%'),
                ]),
              ),
            ),
            if (widget.onRestart != null)
              IconButton(
                tooltip: 'Restart (Tab)',
                onPressed: widget.onRestart,
                icon: const Icon(Icons.refresh_rounded,
                    color: AppTheme.textSecondary),
              ),
          ]);
        },
      );

  @override
  Widget build(BuildContext context) => TypingSurface(
        onChar: _onChar,
        onBackspace: _e.backspace,
        onDeleteWord: () => _e.backspace(wholeWord: true),
        onTab: widget.onRestart,
        onEscape: widget.onExit,
        hint: _hint,
        guide: widget.guide,
        child: LayoutBuilder(builder: (context, box) {
          final compact = box.maxWidth < 600 || box.maxHeight < 360;
          final font = compact ? 21.0 : 27.0;
          final side = compact ? 18.0 : 40.0;
          final headerRoom = widget.header == null ? 0 : 80;
          // As many lines as fit after the live numbers and the hint.
          final lines = ((box.maxHeight - 100 - headerRoom) / (font * 1.65))
              .floor()
              .clamp(1, widget.maxLines);
          return Column(children: [
            if (widget.showProgress)
              ListenableBuilder(
                listenable: _e,
                builder: (_, _) => LinearProgressIndicator(
                  value: _e.progress,
                  minHeight: 3,
                  backgroundColor: AppTheme.cardBorder,
                ),
              ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: side, vertical: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ?widget.header,
                          _live(),
                          const SizedBox(height: 8),
                          TypingText(
                              engine: _e, fontSize: font, maxLines: lines),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ]);
        }),
      );
}

class LiveStat extends StatelessWidget {
  const LiveStat(
      {super.key,
      required this.label,
      required this.value,
      this.color = AppTheme.textPrimary});
  final String label, value;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value,
              style: AppTheme.mono(22, color: color)
                  .copyWith(fontWeight: FontWeight.w600)),
          Text(label, style: AppTheme.body(12, color: AppTheme.textSecondary)),
        ]),
      );
}
