import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Standard page bar: back button, title, optional second line.
class PageBar extends StatelessWidget implements PreferredSizeWidget {
  const PageBar(this.title, {super.key, this.subtitle, this.actions, this.onBack});
  final String title;
  final String? subtitle;
  final List<Widget>? actions;
  final VoidCallback? onBack;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 1);

  @override
  Widget build(BuildContext context) => AppBar(
        backgroundColor: AppTheme.surface,
        elevation: 0,
        titleSpacing: 0,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded, color: AppTheme.textPrimary),
          onPressed: onBack ?? () => Navigator.maybePop(context),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.heading(16, weight: FontWeight.w600)),
            if (subtitle != null)
              Text(subtitle!,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.body(12, color: AppTheme.textSecondary)),
          ],
        ),
        actions: actions,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppTheme.cardBorder),
        ),
      );
}

/// A tappable card with hover feedback and correct button semantics.
class TapCard extends StatelessWidget {
  const TapCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
    this.color = AppTheme.card,
    this.borderColor = AppTheme.cardBorder,
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color color, borderColor;

  @override
  Widget build(BuildContext context) => Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      );
}

class IconTile extends StatelessWidget {
  const IconTile(this.icon, this.color, {super.key, this.size = 46});
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(size * .26),
        ),
        child: Icon(icon, color: color, size: size * .52),
      );
}
