import '../core/typing_engine.dart';
import '../data/lesson_data.dart';
import '../models/game_models.dart';
import 'achievements_service.dart';
import 'lesson_progress_service.dart';
import 'progress_service.dart';
import 'stats_service.dart';

/// Saves a finished session and unlocks whatever it earned. Every typing mode
/// goes through here, so statistics and achievements count them alike.
abstract final class SessionRecorder {
  /// Returns true when [result] beats every earlier session.
  static Future<bool> record(
    String mode,
    TypingResult result, {
    bool finishedLesson = false,
    bool wonRace = false,
  }) =>
      recordNumbers(
        mode,
        wpm: result.wpm.round(),
        accuracy: result.accuracy,
        words: result.wordsTyped,
        seconds: result.seconds.round(),
        finishedLesson: finishedLesson,
        wonRace: wonRace,
      );

  static Future<bool> recordNumbers(
    String mode, {
    required int wpm,
    required double accuracy,
    required int words,
    required int seconds,
    bool finishedLesson = false,
    bool wonRace = false,
  }) async {
    if (words == 0 && !finishedLesson) return false;
    final stats = StatsService();
    final before = stats.getBestWpm();
    await stats.recordSession(TypingSession(
      date: DateTime.now(),
      wpm: wpm,
      accuracy: accuracy,
      wordsTyped: words,
      durationSeconds: seconds,
      mode: mode,
    ));

    final sessions = await stats.getSessions();
    var streak = 0;
    for (final s in sessions.reversed) {
      if (s.accuracy < 90) break;
      streak++;
    }

    final achievements = AchievementsService();
    // "Level Master" needs one whole difficulty; the smaller goals count all.
    final perDifficulty = [
      for (final d in Difficulty.values) ProgressService().completedLevels(d)
    ];
    final total = perDifficulty.fold(0, (a, b) => a + b);
    if (perDifficulty.any((n) => n >= 100)) {
      await achievements.unlock('levels_100');
    }

    await achievements.checkAll(
      bestWpm: stats.getBestWpm(),
      lastAccuracy: accuracy,
      accuracyStreak: streak,
      totalSessions: stats.getTotalSessions(),
      totalWords: stats.getTotalWords(),
      totalTimeSeconds: stats.getTotalTimeSeconds(),
      completedLevels: total.clamp(0, 99),
      firstLesson: finishedLesson,
      allLessons: finishedLesson && _allLessonsDone(),
      timedFirst: mode == 'timed',
      customFirst: mode == 'custom',
      lanFirst: mode == 'lan',
      lanWin: wonRace,
    );
    return wpm > before && before > 0;
  }

  static bool _allLessonsDone() => LessonData.courses.every((c) => c.lessons
      .every((l) => LessonProgressService().isLessonComplete(c.id, l.id)));
}
