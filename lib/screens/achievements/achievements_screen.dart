import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../services/achievements_service.dart';
import '../../widgets/app_scaffold.dart';

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final svc   = AchievementsService();
    final total = svc.total;
    final done  = svc.totalUnlocked;

    const categories = ['speed', 'accuracy', 'progress', 'dedication'];
    const catNames = {
      'speed':       'Speed',
      'accuracy':    'Accuracy',
      'progress':    'Progress',
      'dedication':  'Dedication',
    };
    const catColors = {
      'speed':      AppTheme.primary,
      'accuracy':   AppTheme.gold,
      'progress':   AppTheme.success,
      'dedication': Color(0xFFCE93D8),
    };

    return Scaffold(
      appBar: PageBar('Achievements', subtitle: '$done of $total unlocked'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Total progress bar ──────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  AppTheme.gold.withValues(alpha: 0.12),
                  AppTheme.primary.withValues(alpha: 0.06),
                ]),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                    color: AppTheme.gold.withValues(alpha: 0.3)),
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                  Expanded(
                    child: Text('Unlocked',
                        style: AppTheme.body(13,
                            color: AppTheme.textSecondary)),
                  ),
                  Text('$done / $total',
                      style: AppTheme.heading(18, color: AppTheme.gold)),
                ]),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: total > 0 ? done / total : 0,
                    backgroundColor:
                        AppTheme.gold.withValues(alpha: 0.1),
                    valueColor:
                        const AlwaysStoppedAnimation(AppTheme.gold),
                    minHeight: 8,
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 28),

            // ── Categories ──────────────────────────────────────────────
            ...categories.map((cat) {
              final catAchs =
                  allAchievements.where((a) => a.category == cat).toList();
              final catColor = catColors[cat] ?? AppTheme.primary;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(catNames[cat]!,
                      style: AppTheme.heading(16)),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics:    const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 360,
                      mainAxisSpacing:    10,
                      crossAxisSpacing:   10,
                      mainAxisExtent:     84,
                    ),
                    itemCount:   catAchs.length,
                    itemBuilder: (_, i) {
                      final ach        = catAchs[i];
                      final isUnlocked = svc.isUnlocked(ach.id);
                      return _AchievementCard(
                        achievement: ach,
                        isUnlocked:  isUnlocked,
                        color:       catColor,
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _AchievementCard extends StatelessWidget {
  final Achievement achievement;
  final bool        isUnlocked;
  final Color       color;

  const _AchievementCard({
    required this.achievement,
    required this.isUnlocked,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isUnlocked
            ? color.withValues(alpha: 0.10)
            : AppTheme.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isUnlocked
              ? color.withValues(alpha: 0.40)
              : AppTheme.cardBorder,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isUnlocked ? achievement.icon : Icons.lock_outline_rounded,
            size: 26,
            color: isUnlocked ? color : AppTheme.textMuted,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment:  MainAxisAlignment.center,
              children: [
                Text(
                  achievement.title,
                  style: AppTheme.body(13,
                      color:  isUnlocked
                          ? AppTheme.textPrimary
                          : AppTheme.textSecondary,
                      weight: FontWeight.bold),
                  maxLines:  1,
                  overflow:  TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  achievement.description,
                  style:    AppTheme.body(11, color: AppTheme.textSecondary),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (isUnlocked)
            Icon(Icons.check_circle, color: color, size: 16),
        ],
      ),
    );
  }
}