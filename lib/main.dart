import 'package:flutter/material.dart';
import 'theme/app_theme.dart';
import 'services/profile_service.dart';
import 'services/progress_service.dart';
import 'services/stats_service.dart';
import 'services/achievements_service.dart';
import 'services/sound_service.dart';
import 'services/lesson_progress_service.dart';
import 'screens/home/home_screen.dart';
import 'widgets/achievement_toast.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ProfileService().init();
  await Future.wait([
    ProgressService().init(),
    StatsService().init(),
    AchievementsService().init(),
    SoundService().init(),
    LessonProgressService().init(),
  ]);

  // If no saved profile exists, silently create a Guest profile in memory.
  // Users go straight to the home screen — no forced sign-up on first visit.
  ProfileService().ensureGuestProfile();

  runApp(const TypingQuestApp());
}

class TypingQuestApp extends StatefulWidget {
  const TypingQuestApp({super.key});

  @override
  State<TypingQuestApp> createState() => _TypingQuestAppState();
}

class _TypingQuestAppState extends State<TypingQuestApp> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    // One handler for the whole app, so unlocks show on every page.
    AchievementsService().onUnlock = (achievement) {
      final overlay = _navigator.currentState?.overlay;
      if (overlay == null) return;
      SoundService().playAchievement();
      showAchievementToast(overlay, achievement);
    };
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TypingQuest',
      navigatorKey: _navigator,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      home: const HomeScreen(),
    );
  }
}
