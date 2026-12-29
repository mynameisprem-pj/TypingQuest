import 'package:flutter/material.dart';
import '../../data/lesson_data.dart';
import '../../services/lesson_progress_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_scaffold.dart';
import 'exercise_screen.dart';

class LessonDetailScreen extends StatefulWidget {
  final LessonCourse course;
  const LessonDetailScreen({super.key, required this.course});

  @override
  State<LessonDetailScreen> createState() => _LessonDetailScreenState();
}

class _LessonDetailScreenState extends State<LessonDetailScreen> {
  final _p = LessonProgressService();

  Future<void> _open(Lesson lesson, int start) async {
    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ExerciseScreen(
            course: widget.course, lesson: lesson, startExercise: start),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final lessons = widget.course.lessons;
    return Scaffold(
      appBar: PageBar(widget.course.title, subtitle: '${lessons.length} lessons'),
      body: SafeArea(
        child: ListView.separated(
          padding: const EdgeInsets.all(18),
          itemCount: lessons.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (_, i) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: _row(i, lessons[i]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(int i, Lesson lesson) {
    final course = widget.course;
    final done = _p.isLessonComplete(course.id, lesson.id);
    final reached = _p.getHighestExercise(course.id, lesson.id) + 1;
    final best = _p.getBestWpm(course.id, lesson.id);
    final unlocked =
        i == 0 || _p.isLessonComplete(course.id, course.lessons[i - 1].id);
    final total = lesson.exercises.length;
    final started = !done && reached > 0;
    final color = done
        ? AppTheme.success
        : unlocked
            ? AppTheme.primary
            : AppTheme.textMuted;

    return TapCard(
      padding: const EdgeInsets.all(16),
      // Resume at the first exercise that has not been finished.
      onTap: unlocked
          ? () => _open(lesson, started ? reached.clamp(0, total - 1) : 0)
          : null,
      child: Row(children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: color.withValues(alpha: .14), shape: BoxShape.circle),
          child: done
              ? Icon(Icons.check_rounded, color: color, size: 20)
              : unlocked
                  ? Text('${i + 1}', style: AppTheme.heading(14, color: color))
                  : Icon(Icons.lock_outline_rounded, color: color, size: 17),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(lesson.title,
                style: AppTheme.body(15,
                    weight: FontWeight.w600,
                    color: unlocked
                        ? AppTheme.textPrimary
                        : AppTheme.textSecondary)),
            const SizedBox(height: 3),
            Text(lesson.subtitle,
                style: AppTheme.body(13, color: AppTheme.textSecondary)),
            const SizedBox(height: 6),
            Text(
              [
                done
                    ? 'Complete'
                    : started
                        ? '$reached of $total exercises done'
                        : '$total exercises',
                if (best > 0) 'best $best wpm',
              ].join('  ·  '),
              style: AppTheme.body(12,
                  color: AppTheme.textSecondary, weight: FontWeight.w600),
            ),
          ]),
        ),
        if (unlocked)
          const Icon(Icons.chevron_right_rounded, color: AppTheme.textMuted),
      ]),
    );
  }
}
