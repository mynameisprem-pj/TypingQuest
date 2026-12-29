import 'package:flutter/material.dart';
import '../../data/lesson_data.dart';
import '../../services/lesson_progress_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_scaffold.dart';
import 'lesson_detail_screen.dart';

class LessonsHomeScreen extends StatefulWidget {
  const LessonsHomeScreen({super.key});

  @override
  State<LessonsHomeScreen> createState() => _LessonsHomeScreenState();
}

class _LessonsHomeScreenState extends State<LessonsHomeScreen> {
  final _progress = LessonProgressService();

  static const _colors = [
    AppTheme.primary,
    Color(0xFF0CA678),
    Color(0xFFE67700),
    Color(0xFFD6336C),
    Color(0xFF7048E8),
    Color(0xFFE8590C),
  ];

  int _done(LessonCourse c) => _progress.completedLessonsInCourse(
      c.id, [for (final l in c.lessons) l.id]);

  Future<void> _open(LessonCourse course) async {
    await _progress.markCourseStarted(course.id);
    if (!mounted) return;
    await Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) => LessonDetailScreen(course: course)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    const courses = LessonData.courses;
    final done = courses.fold(0, (n, c) => n + _done(c));
    final total = courses.fold(0, (n, c) => n + c.lessons.length);
    return Scaffold(
      appBar: const PageBar('Lessons',
          subtitle: 'Touch typing, finger by finger'),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(18), children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('$done of $total lessons complete',
                      style: AppTheme.heading(20)),
                  const SizedBox(height: 10),
                  _Bar(value: done / total, color: AppTheme.primary),
                  const SizedBox(height: 22),
                  LayoutBuilder(builder: (context, box) {
                    final columns = box.maxWidth >= 680 ? 2 : 1;
                    final width = (box.maxWidth - 14 * (columns - 1)) / columns;
                    return Wrap(spacing: 14, runSpacing: 14, children: [
                      for (final (i, c) in courses.indexed)
                        SizedBox(width: width, child: _card(c, _colors[i])),
                    ]);
                  }),
                ],
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _card(LessonCourse c, Color color) {
    final done = _done(c);
    final complete = done == c.lessons.length;
    return TapCard(
      onTap: () => _open(c),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconTile(c.icon, color),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(c.title, style: AppTheme.heading(15))),
              if (complete)
                const Icon(Icons.check_circle_rounded,
                    color: AppTheme.success, size: 18),
            ]),
            const SizedBox(height: 4),
            Text(c.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.body(13, color: AppTheme.textSecondary)
                    .copyWith(height: 1.4)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _Bar(value: done / c.lessons.length, color: color)),
              const SizedBox(width: 10),
              Text('$done/${c.lessons.length}',
                  style: AppTheme.body(12, color: AppTheme.textSecondary)),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.value, required this.color});
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: value,
          minHeight: 6,
          backgroundColor: AppTheme.cardBorder,
          valueColor: AlwaysStoppedAnimation(color),
        ),
      );
}
