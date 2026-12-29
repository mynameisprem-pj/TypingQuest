import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../services/achievements_service.dart';

final List<Achievement> _waiting = [];

/// Announces unlocked achievements above whatever page is open. One session
/// can unlock several; they share a single message.
void showAchievementToast(OverlayState overlay, Achievement achievement) {
  _waiting.add(achievement);
  if (_waiting.length > 1) return;
  Future.delayed(const Duration(milliseconds: 400), () {
    final unlocked = List.of(_waiting);
    _waiting.clear();
    if (!overlay.mounted) return;
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _AchievementToast(
        achievements: unlocked,
        onDismiss: () => entry.remove(),
      ),
    );
    overlay.insert(entry);
  });
}

class _AchievementToast extends StatefulWidget {
  final List<Achievement> achievements;
  final VoidCallback onDismiss;

  const _AchievementToast({
    required this.achievements,
    required this.onDismiss,
  });

  @override
  State<_AchievementToast> createState() => _AchievementToastState();
}

class _AchievementToastState extends State<_AchievementToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<Offset> _slide;
  late final Animation<double>  _fade;

  @override
  void initState() {
    super.initState();

    // 350 ms is snappy but not jarring on low-end hardware.
    _ctrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 350),
    );

    _slide = Tween<Offset>(
      begin: const Offset(0, 1),
      end:   Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));

    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);

    _ctrl.forward();

    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) {
        _ctrl.reverse().then((_) => widget.onDismiss());
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.achievements;
    final many = all.length > 1;
    return Positioned(
      bottom: 24 + MediaQuery.paddingOf(context).bottom,
      left:   0,
      right:  0,
      child: IgnorePointer(child: SlideTransition(
        position: _slide,
        child: FadeTransition(
          opacity: _fade,
          child: Center(
            child: Material(type: MaterialType.transparency, child: Container(
              constraints: const BoxConstraints(maxWidth: 380),
              margin:  const EdgeInsets.symmetric(horizontal: 24),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color:        AppTheme.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppTheme.gold.withValues(alpha: 0.6),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color:      AppTheme.gold.withValues(alpha: 0.18),
                    blurRadius: 16,
                  ),
                ],
              ),
              child: Row(
                children: [
                  Icon(all.first.icon, size: 28, color: AppTheme.gold),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          many
                              ? '${all.length} achievements unlocked'
                              : 'Achievement unlocked',
                          style: AppTheme.body(11, color: AppTheme.textSecondary),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          all.map((a) => a.title).join(', '),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.heading(many ? 14 : 16),
                        ),
                        if (!many)
                          Text(
                            all.first.description,
                            style: AppTheme.body(12,
                                color: AppTheme.textSecondary),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            ),
          ),
        ),
      )),
    );
  }
}
