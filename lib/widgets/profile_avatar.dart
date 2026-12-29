import 'package:flutter/material.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';

/// Initials on a colour. The profile's `avatar` field stores the colour as
/// "c0".."c7"; profiles saved before that get a stable colour from their id.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar(this.profile, {super.key, this.size = 36});
  final UserProfile profile;
  final double size;

  static const colors = [
    Color(0xFF4C6EF5),
    Color(0xFF087F5B),
    Color(0xFFC2255C),
    Color(0xFF9C36B5),
    Color(0xFFD9480F),
    Color(0xFF1971C2),
    Color(0xFF5F3DC4),
    Color(0xFF495057),
  ];

  static int colorIndex(UserProfile p) {
    if (p.avatar.length == 2 && p.avatar[0] == 'c') {
      final i = int.tryParse(p.avatar[1]);
      if (i != null && i < colors.length) return i;
    }
    return p.id.codeUnits.fold(0, (a, b) => a + b) % colors.length;
  }

  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    if (parts.isEmpty) return '?';
    final first = parts.first.characters.first;
    final last = parts.length > 1 ? parts.last.characters.first : '';
    return (first + last).toUpperCase();
  }

  @override
  Widget build(BuildContext context) =>
      InitialsBadge(initials(profile.name), colors[colorIndex(profile)], size: size);
}

class InitialsBadge extends StatelessWidget {
  const InitialsBadge(this.text, this.color, {super.key, this.size = 36});
  final String text;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Text(text,
            style: AppTheme.body(size * .38,
                color: Colors.white, weight: FontWeight.w600)),
      );
}
