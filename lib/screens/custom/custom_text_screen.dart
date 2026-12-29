import 'package:flutter/material.dart';
import '../../core/typing_engine.dart';
import '../../services/session_recorder.dart';
import '../../services/sound_service.dart';
import '../../services/stats_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/result_dashboard.dart';
import '../../widgets/typing_session_view.dart';
import '../../widgets/typing_surface.dart';

class CustomTextScreen extends StatefulWidget {
  const CustomTextScreen({super.key});
  @override
  State<CustomTextScreen> createState() => _CustomTextScreenState();
}

class _CustomTextScreenState extends State<CustomTextScreen> {
  static const _minWords = 5;
  static const _presets = {
    'Alphabet': 'the quick brown fox jumps over the lazy dog',
    'Nepal':
        'Nepal is a landlocked country in South Asia.\n\nIt is home to eight of the ten tallest mountains in the world, including Mount Everest.\n\nThe capital city is Kathmandu, which is also the largest city in Nepal.',
    'Computer basics':
        'A computer is an electronic device that processes data.\n\nIt takes input from the user, processes it, and produces output.\n\nModern computers can perform billions of calculations per second.',
    'Code':
        'void main() {\n  print("Hello, World!");\n  int x = 42;\n  if (x > 0) {\n    print("Positive number");\n  }\n}',
  };

  final _text = TextEditingController();
  TypingEngine? _engine;
  TypingResult? _result;
  int _previousBest = 0;
  bool _best = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _start() {
    FocusScope.of(context).unfocus();
    setState(() {
      _engine = TypingEngine.fromText(_text.text);
      _result = null;
    });
  }

  void _edit() => setState(() {
        _engine = null;
        _result = null;
      });

  Future<void> _onFinished(TypingResult r, {required bool timedOut}) async {
    _previousBest = StatsService().getBestWpm();
    _best = _previousBest > 0 && r.wpm.round() > _previousBest;
    setState(() => _result = r);
    SoundService().playLevelComplete();
    await SessionRecorder.record('custom', r);
  }

  @override
  Widget build(BuildContext context) {
    final engine = _engine, result = _result;
    return PopScope(
      canPop: engine == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _edit();
      },
      child: Scaffold(
        backgroundColor: AppTheme.background,
        appBar: PageBar('Custom text',
            subtitle: engine == null ? 'Practise with your own text' : null),
        body: SafeArea(
          child: engine == null
              ? _editor()
              : result == null
                  ? TypingSessionView(
                      engine: engine,
                      onFinished: _onFinished,
                      onRestart: _start,
                      onExit: _edit,
                    )
                  : TypingSurface(
                      enabled: false,
                      onChar: (_) {},
                      onBackspace: () {},
                      onTab: _start,
                      onEnter: _start,
                      onEscape: _edit,
                      child: ResultDashboard(
                        result: result,
                        testType: 'custom ${engine.words.length}',
                        personalBest: _best,
                        previousBest: _previousBest,
                        actions: [
                          ResultAction('Try again', Icons.refresh_rounded, _start,
                              primary: true, shortcut: 'Tab'),
                          ResultAction('Change text', Icons.edit_outlined, _edit,
                              shortcut: 'Esc'),
                        ],
                      ),
                    ),
        ),
      ),
    );
  }

  Widget _editor() => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: ValueListenableBuilder(
              valueListenable: _text,
              builder: (context, value, field) {
                final words = value.text
                    .split(RegExp(r'\s+'))
                    .where((w) => w.isNotEmpty)
                    .length;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(spacing: 8, runSpacing: 8, children: [
                      for (final p in _presets.entries)
                        ActionChip(
                          label: Text(p.key),
                          labelStyle: AppTheme.body(13),
                          backgroundColor: AppTheme.surface,
                          side: const BorderSide(color: AppTheme.cardBorder),
                          onPressed: () => _text.text = p.value,
                        ),
                    ]),
                    const SizedBox(height: 14),
                    Expanded(child: field!),
                    const SizedBox(height: 8),
                    Text(
                      words < _minWords
                          ? 'Add at least $_minWords words to start'
                          : '$words words  ·  ${value.text.length} characters',
                      style: AppTheme.body(13, color: AppTheme.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: words >= _minWords ? _start : null,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('Start typing'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 50),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                );
              },
              child: TextField(
                controller: _text,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                style: AppTheme.mono(15),
                decoration: const InputDecoration(
                  hintText: 'Paste or type your text here',
                  fillColor: AppTheme.card,
                  contentPadding: EdgeInsets.all(16),
                ),
              ),
            ),
          ),
        ),
      );
}
