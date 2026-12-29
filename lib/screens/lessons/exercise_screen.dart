import 'package:flutter/material.dart';
import '../../core/typing_engine.dart';
import '../../data/lesson_data.dart';
import '../../services/lesson_progress_service.dart';
import '../../services/session_recorder.dart';
import '../../services/sound_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/result_dashboard.dart';
import '../../widgets/typing_session_view.dart';
import '../../widgets/typing_surface.dart';

class ExerciseScreen extends StatefulWidget {
  final LessonCourse course;
  final Lesson lesson;
  final int startExercise;

  const ExerciseScreen({
    super.key,
    required this.course,
    required this.lesson,
    required this.startExercise,
  });

  @override
  State<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends State<ExerciseScreen> {
  late int _index = widget.startExercise;
  late TypingEngine _engine = _newEngine();
  TypingResult? _result;

  LessonExercise get _exercise => widget.lesson.exercises[_index];
  bool get _isLast => _index == widget.lesson.exercises.length - 1;

  // A wrong key does not move on: lessons are about finding the right one.
  TypingEngine _newEngine() =>
      TypingEngine.fromText(_exercise.text, stopOnError: true);

  void _open(int index) => setState(() {
        _index = index;
        _engine = _newEngine();
        _result = null;
      });

  void _next() => _isLast ? Navigator.maybePop(context) : _open(_index + 1);

  Future<void> _onFinished(TypingResult r, {required bool timedOut}) async {
    setState(() => _result = r);
    SoundService().playLevelComplete();
    final progress = LessonProgressService();
    final course = widget.course, lesson = widget.lesson;
    final finishedLesson = _isLast;
    await progress.markExerciseComplete(
        course.id, lesson.id, _index, r.wpm.round(), r.accuracy);
    if (finishedLesson) {
      final i = course.lessons.indexWhere((l) => l.id == lesson.id);
      await progress.markLessonComplete(course.id, lesson.id, i < 0 ? 0 : i);
    }
    await SessionRecorder.record('lesson', r, finishedLesson: finishedLesson);
  }

  Widget _hint() => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppTheme.primaryLight,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.info_outline_rounded,
                color: AppTheme.primary, size: 17),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(_exercise.hint,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.body(13).copyWith(height: 1.4)),
          ),
        ]),
      );

  Widget _steps() => Row(children: [
        for (var i = 0; i < widget.lesson.exercises.length; i++)
          Expanded(
            child: Container(
              height: 4,
              margin: const EdgeInsets.symmetric(horizontal: 1),
              color: i < _index || (i == _index && _result != null)
                  ? AppTheme.success
                  : i == _index
                      ? AppTheme.primary
                      : AppTheme.cardBorder,
            ),
          ),
      ]);

  @override
  Widget build(BuildContext context) {
    final result = _result;
    final total = widget.lesson.exercises.length;
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: PageBar(widget.lesson.title,
          subtitle: 'Exercise ${_index + 1} of $total  ·  ${_exercise.title}'),
      body: SafeArea(
        child: Column(children: [
          _steps(),
          Expanded(
            child: result == null
                ? TypingSessionView(
                    engine: _engine,
                    guide: KeyGuide.hands,
                    header: MediaQuery.sizeOf(context).height < 480
                        ? null
                        : _hint(),
                    maxLines: 3,
                    showProgress: false,
                    onFinished: _onFinished,
                    onRestart: () => _open(_index),
                    onExit: () => Navigator.maybePop(context),
                  )
                : TypingSurface(
                    enabled: false,
                    onChar: (_) {},
                    onBackspace: () {},
                    onTab: () => _open(_index),
                    onEnter: _next,
                    onEscape: () => Navigator.maybePop(context),
                    child: ResultDashboard(
                      result: result,
                      testType: 'exercise ${_index + 1}',
                      verdict: ResultVerdict(
                          _isLast
                              ? '${widget.lesson.title} complete'
                              : 'Exercise ${_index + 1} complete',
                          passed: true),
                      previousBest: LessonProgressService()
                          .getBestWpm(widget.course.id, widget.lesson.id),
                      actions: [
                        ResultAction(
                            _isLast ? 'Finish lesson' : 'Next exercise',
                            _isLast
                                ? Icons.check_rounded
                                : Icons.arrow_forward_rounded,
                            _next,
                            primary: true,
                            shortcut: 'Enter'),
                        ResultAction('Repeat', Icons.refresh_rounded,
                            () => _open(_index),
                            shortcut: 'Tab'),
                      ],
                    ),
                  ),
          ),
        ]),
      ),
    );
  }
}
