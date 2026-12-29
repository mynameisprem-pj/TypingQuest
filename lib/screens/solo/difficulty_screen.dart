import 'package:flutter/material.dart';
import '../../models/game_models.dart';
import '../../services/progress_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_scaffold.dart';
import 'level_select_screen.dart';

class DifficultyScreen extends StatefulWidget {
  const DifficultyScreen({super.key});

  @override
  State<DifficultyScreen> createState() => _DifficultyScreenState();
}

class _DifficultyScreenState extends State<DifficultyScreen> {
  static const _style = {
    Difficulty.beginner: (Icons.keyboard_outlined, Color(0xFF0CA678)),
    Difficulty.intermediate: (Icons.speed_outlined, Color(0xFFE67700)),
    Difficulty.master: (Icons.trending_up_rounded, Color(0xFFE03131)),
  };

  Future<void> _open(Difficulty d) async {
    await Navigator.push(
        context,
        MaterialPageRoute<void>(
            builder: (_) => LevelSelectScreen(difficulty: d)));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const PageBar('Solo practice',
            subtitle: '100 levels per difficulty'),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: ListView(
                padding: const EdgeInsets.all(18),
                shrinkWrap: true,
                children: [
                  for (final d in Difficulty.values) ...[
                    _card(d),
                    const SizedBox(height: 14),
                  ],
                ],
              ),
            ),
          ),
        ),
      );

  Widget _card(Difficulty d) {
    final (icon, color) = _style[d]!;
    final progress = ProgressService();
    final done = progress.completedLevels(d);
    return TapCard(
      onTap: () => _open(d),
      padding: const EdgeInsets.all(20),
      child: Row(children: [
        IconTile(icon, color, size: 52),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.label, style: AppTheme.heading(18)),
            const SizedBox(height: 2),
            Text(d.description,
                style: AppTheme.body(13, color: AppTheme.textSecondary)),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: done / 100,
                minHeight: 6,
                backgroundColor: AppTheme.cardBorder,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: Text('$done of 100 levels complete',
                    style: AppTheme.body(12, color: AppTheme.textSecondary)),
              ),
              const Icon(Icons.star_rounded, color: AppTheme.gold, size: 16),
              const SizedBox(width: 4),
              Text('${progress.getTotalStars(d)} / 300',
                  style: AppTheme.body(12, color: AppTheme.textSecondary)),
            ]),
          ]),
        ),
        const SizedBox(width: 8),
        const Icon(Icons.chevron_right_rounded, color: AppTheme.textMuted),
      ]),
    );
  }
}
