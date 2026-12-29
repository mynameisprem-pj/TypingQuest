import 'package:flutter/material.dart' show IconData, Icons;
import 'package:shared_preferences/shared_preferences.dart';
import 'profile_service.dart';

// ── Achievement Definition ─────────────────────────────────────────────────
class Achievement {
  final String id;
  final String title;
  final String description;
  final IconData icon;
  final String category; // 'speed' | 'accuracy' | 'progress' | 'dedication'

  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.category,
  });
}

// ── All Achievements ───────────────────────────────────────────────────────
const List<Achievement> allAchievements = [
  // Speed
  Achievement(id: 'wpm_10', title: 'First Steps', description: 'Reach 10 WPM', icon: Icons.directions_walk_rounded, category: 'speed'),
  Achievement(id: 'wpm_20', title: 'Finding Rhythm', description: 'Reach 20 WPM', icon: Icons.directions_run_rounded, category: 'speed'),
  Achievement(id: 'wpm_30', title: 'Steady Typist', description: 'Reach 30 WPM', icon: Icons.trending_up_rounded, category: 'speed'),
  Achievement(id: 'wpm_40', title: 'Fluent', description: 'Reach 40 WPM', icon: Icons.speed_rounded, category: 'speed'),
  Achievement(id: 'wpm_50', title: 'Above Average', description: 'Reach 50 WPM', icon: Icons.bolt_rounded, category: 'speed'),
  Achievement(id: 'wpm_60', title: 'Professional Pace', description: 'Reach 60 WPM', icon: Icons.work_outline_rounded, category: 'speed'),
  Achievement(id: 'wpm_80', title: 'Expert', description: 'Reach 80 WPM', icon: Icons.rocket_launch_outlined, category: 'speed'),
  Achievement(id: 'wpm_100', title: 'Century', description: 'Reach 100 WPM', icon: Icons.military_tech_outlined, category: 'speed'),

  // Accuracy
  Achievement(id: 'acc_90', title: 'Careful', description: 'Complete a session at 90%+ accuracy', icon: Icons.visibility_outlined, category: 'accuracy'),
  Achievement(id: 'acc_95', title: 'Precise', description: 'Complete a session at 95%+ accuracy', icon: Icons.gps_fixed_rounded, category: 'accuracy'),
  Achievement(id: 'acc_100', title: 'Flawless', description: 'Complete a session with 100% accuracy', icon: Icons.diamond_outlined, category: 'accuracy'),
  Achievement(id: 'acc_streak_5', title: 'Consistent', description: '5 sessions in a row above 90% accuracy', icon: Icons.show_chart_rounded, category: 'accuracy'),

  // Progress
  Achievement(id: 'levels_10', title: 'Ten Levels', description: 'Complete 10 solo levels', icon: Icons.looks_one_outlined, category: 'progress'),
  Achievement(id: 'levels_50', title: 'Fifty Levels', description: 'Complete 50 solo levels', icon: Icons.stacked_bar_chart_rounded, category: 'progress'),
  Achievement(id: 'levels_100', title: 'Difficulty Complete', description: 'Complete all 100 solo levels in one difficulty', icon: Icons.workspace_premium_outlined, category: 'progress'),
  Achievement(id: 'lesson_1', title: 'First Lesson', description: 'Complete your first lesson', icon: Icons.menu_book_outlined, category: 'progress'),
  Achievement(id: 'lesson_all', title: 'Course Graduate', description: 'Complete all lessons', icon: Icons.school_outlined, category: 'progress'),
  Achievement(id: 'timed_first', title: 'On the Clock', description: 'Complete a timed challenge', icon: Icons.timer_outlined, category: 'progress'),
  Achievement(id: 'custom_first', title: 'Your Own Words', description: 'Practice with custom text', icon: Icons.edit_outlined, category: 'progress'),
  Achievement(id: 'lan_first', title: 'Race Finisher', description: 'Finish a LAN race', icon: Icons.flag_outlined, category: 'progress'),
  Achievement(id: 'lan_win', title: 'Race Winner', description: 'Win a LAN race', icon: Icons.emoji_events_outlined, category: 'progress'),

  // Dedication
  Achievement(id: 'sessions_5', title: 'Regular', description: 'Complete 5 practice sessions', icon: Icons.event_available_outlined, category: 'dedication'),
  Achievement(id: 'sessions_25', title: 'Dedicated', description: 'Complete 25 practice sessions', icon: Icons.event_repeat_outlined, category: 'dedication'),
  Achievement(id: 'sessions_100', title: 'Committed', description: 'Complete 100 practice sessions', icon: Icons.verified_outlined, category: 'dedication'),
  Achievement(id: 'words_100', title: '100 Words', description: 'Type 100 words total', icon: Icons.notes_rounded, category: 'dedication'),
  Achievement(id: 'words_1000', title: '1,000 Words', description: 'Type 1,000 words total', icon: Icons.article_outlined, category: 'dedication'),
  Achievement(id: 'words_10000', title: '10,000 Words', description: 'Type 10,000 words total', icon: Icons.library_books_outlined, category: 'dedication'),
  Achievement(id: 'time_30min', title: '30 Minutes', description: 'Practice for 30 minutes total', icon: Icons.schedule_rounded, category: 'dedication'),
  Achievement(id: 'time_1hr', title: 'One Hour', description: 'Practice for 1 hour total', icon: Icons.hourglass_bottom_rounded, category: 'dedication'),
  Achievement(id: 'time_5hr', title: 'Five Hours', description: 'Practice for 5 hours total', icon: Icons.history_rounded, category: 'dedication'),
];

// O(1) lookup map — built once at startup from the list above.
final Map<String, Achievement> _achievementMap = {
  for (final a in allAchievements) a.id: a,
};

// ── Achievements Service ───────────────────────────────────────────────────
class AchievementsService {
  static final AchievementsService _i = AchievementsService._();
  factory AchievementsService() => _i;
  AchievementsService._();

  SharedPreferences? _prefs;

  /// Fires whenever a new achievement is unlocked.
  Function(Achievement)? onUnlock;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
  }

  String get _prefix => ProfileService().keyPrefix;

  // ── Core unlock logic ─────────────────────────────────────────────────

  bool isUnlocked(String id) =>
      _prefs?.getBool('${_prefix}ach_$id') ?? false;

  Future<bool> unlock(String id) async {
    if (isUnlocked(id)) return false;
    await _prefs?.setBool('${_prefix}ach_$id', true);
    final ach = _achievementMap[id]; // O(1) — was O(n) linear search
    if (ach != null) onUnlock?.call(ach);
    return true;
  }

  // ── Queries ───────────────────────────────────────────────────────────

  List<Achievement> getUnlocked() =>
      allAchievements.where((a) => isUnlocked(a.id)).toList();

  List<Achievement> getLocked() =>
      allAchievements.where((a) => !isUnlocked(a.id)).toList();

  int get totalUnlocked => allAchievements.where((a) => isUnlocked(a.id)).length;
  int get total         => allAchievements.length;

  // ── Bulk check & auto-unlock ──────────────────────────────────────────

  /// Call after any game session with the stats that may have changed.
  ///
  /// [accuracyStreak] — number of consecutive sessions above 90 % accuracy.
  /// Pass this so the [acc_streak_5] achievement can be checked. Previously
  /// this parameter was missing and the achievement could never unlock.
  Future<void> checkAll({
    int?    bestWpm,
    double? lastAccuracy,
    int?    accuracyStreak,   // consecutive sessions >= 90 % accuracy
    int?    totalSessions,
    int?    totalWords,
    int?    totalTimeSeconds,
    int?    completedLevels,
    bool    firstLesson  = false,
    bool    allLessons   = false,
    bool    timedFirst   = false,
    bool    customFirst  = false,
    bool    lanFirst     = false,
    bool    lanWin       = false,
  }) async {
    // Speed
    if (bestWpm != null) {
      if (bestWpm >= 10)  await unlock('wpm_10');
      if (bestWpm >= 20)  await unlock('wpm_20');
      if (bestWpm >= 30)  await unlock('wpm_30');
      if (bestWpm >= 40)  await unlock('wpm_40');
      if (bestWpm >= 50)  await unlock('wpm_50');
      if (bestWpm >= 60)  await unlock('wpm_60');
      if (bestWpm >= 80)  await unlock('wpm_80');
      if (bestWpm >= 100) await unlock('wpm_100');
    }

    // Accuracy
    if (lastAccuracy != null) {
      if (lastAccuracy >= 90)  await unlock('acc_90');
      if (lastAccuracy >= 95)  await unlock('acc_95');
      if (lastAccuracy >= 100) await unlock('acc_100');
    }
    if ((accuracyStreak ?? 0) >= 5) await unlock('acc_streak_5');

    // Sessions
    if (totalSessions != null) {
      if (totalSessions >= 5)   await unlock('sessions_5');
      if (totalSessions >= 25)  await unlock('sessions_25');
      if (totalSessions >= 100) await unlock('sessions_100');
    }

    // Words
    if (totalWords != null) {
      if (totalWords >= 100)   await unlock('words_100');
      if (totalWords >= 1000)  await unlock('words_1000');
      if (totalWords >= 10000) await unlock('words_10000');
    }

    // Time
    if (totalTimeSeconds != null) {
      if (totalTimeSeconds >= 1800)  await unlock('time_30min');
      if (totalTimeSeconds >= 3600)  await unlock('time_1hr');
      if (totalTimeSeconds >= 18000) await unlock('time_5hr');
    }

    // Levels
    if (completedLevels != null) {
      if (completedLevels >= 10)  await unlock('levels_10');
      if (completedLevels >= 50)  await unlock('levels_50');
      if (completedLevels >= 100) await unlock('levels_100');
    }

    // One-time flags
    if (firstLesson)  await unlock('lesson_1');
    if (allLessons)   await unlock('lesson_all');
    if (timedFirst)   await unlock('timed_first');
    if (customFirst)  await unlock('custom_first');
    if (lanFirst)     await unlock('lan_first');
    if (lanWin)       await unlock('lan_win');
  }
}