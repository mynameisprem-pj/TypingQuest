import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:typingquest/screens/achievements/achievements_screen.dart';
import 'package:typingquest/screens/custom/custom_text_screen.dart';
import 'package:typingquest/screens/fun/arcade/arcade_game.dart';
import 'package:typingquest/screens/fun/arcade/arcade_screen.dart';
import 'package:typingquest/screens/fun/arcade/catalog.dart';
import 'package:typingquest/screens/fun/fun_hub_screen.dart';
import 'package:typingquest/screens/home/home_screen.dart';
import 'package:typingquest/screens/lan/host_screen.dart';
import 'package:typingquest/screens/lan/join_screen.dart';
import 'package:typingquest/screens/lan/lan_menu_screen.dart';
import 'package:typingquest/screens/lessons/lessons_home_screen.dart';
import 'package:typingquest/screens/profile/profile_select_screen.dart';
import 'package:typingquest/screens/solo/difficulty_screen.dart';
import 'package:typingquest/screens/stats/stats_screen.dart';
import 'package:typingquest/screens/timed/timed_challenge_screen.dart';
import 'package:typingquest/theme/app_theme.dart';

const sizes = {
  'small phone': Size(320, 568),
  'phone': Size(390, 844),
  'phone on its side': Size(844, 390),
  'desktop': Size(1440, 900),
};

Future<void> open(WidgetTester tester, Widget screen, Size size) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(theme: AppTheme.theme, home: screen));
  await tester.pump(const Duration(milliseconds: 500));
}

/// Plays [game] for [seconds], typing the suggested or first live letter
/// [cps] times a second. Every [slip]th key is wrong.
void play(ArcadeGame game,
    {double seconds = 90, double cps = 5, int slip = 12, Size? size}) {
  game.size = size ?? game.size;
  game.start();
  var due = 0.0, keys = 0;
  for (var t = 0.0; t < seconds && !game.over; t += 1 / 60) {
    game.step(1 / 60);
    due += cps / 60;
    if (cps == 0 || due < 1 || game.over) continue;
    due = 0;
    keys++;
    var next = game.nextChar;
    if (next == null && game is TargetTyping) {
      final live = game.live.where((t) => !t.avoid).toList()
        ..sort((a, b) => game.urgency(b).compareTo(game.urgency(a)));
      if (live.isNotEmpty) next = live.first.word[0];
    }
    if (next != null) game.onChar(slip > 0 && keys % slip == 0 ? '~' : next);
    if (keys % 40 == 0) game.onBackspace();
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  final screens = <String, Widget Function()>{
    'home': () => const HomeScreen(),
    'solo': () => const DifficultyScreen(),
    'lessons': () => const LessonsHomeScreen(),
    'timed': () => const TimedChallengeScreen(),
    'custom': () => const CustomTextScreen(),
    'games': () => const FunHubScreen(),
    'lan': () => const LanMenuScreen(),
    'host': () => const HostScreen(),
    'join': () => const JoinScreen(),
    'stats': () => const StatsScreen(),
    'achievements': () => const AchievementsScreen(),
    'profiles': () => const ProfileSelectScreen(),
  };
  for (final size in sizes.entries) {
    for (final screen in screens.entries) {
      testWidgets('${screen.key} fits a ${size.key}', (tester) async {
        await open(tester, screen.value(), size.value);
      });
    }
  }

  for (final spec in [wordRainSpec, ...arcadeGames]) {
    for (final size in sizes.entries) {
      testWidgets('${spec.title} runs on a ${size.key}', (tester) async {
        await open(tester, ArcadeScreen(spec), size.value);
        final rain = spec == wordRainSpec;
        final start = find.text(rain ? 'START GAME' : 'Start');
        await tester.ensureVisible(start);
        await tester.tap(start);
        // Few keys: in Code Breaker wrong ones end the game quickly.
        for (var i = 0; i < 120; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          if (i % 40 == 0) await tester.sendKeyEvent(LogicalKeyboardKey.keyE);
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        if (rain) {
          expect(find.text('Game Paused'), findsOneWidget);
          await tester.tap(find.text('H'));
          await tester.tap(find.text('Resume'));
          for (var i = 0; i < 800; i++) {
            await tester.pump(const Duration(milliseconds: 50));
          }
          await tester.ensureVisible(find.text('Change Mode'));
          await tester.tap(find.text('Change Mode'));
          await tester.pump();
          expect(start, findsOneWidget);
          return;
        }
        expect(find.text('Paused'), findsOneWidget);
        await tester.tap(find.text('End game'));
        await tester.pump();
        expect(find.text('Start'), findsOneWidget);
      });
    }

    for (var level = 0; level < 3; level++) {
      for (final size in const [Size(800, 600), Size(390, 460)]) {
        test('${spec.title} level $level survives typing at $size', () {
          final game = spec.create(level);
          play(game, size: size, seconds: 240, cps: 4 + level * 3);
          expect(game.hits, greaterThan(20));
          expect(game.score, greaterThan(0));
          expect(game.accuracy, inInclusiveRange(50, 100));
          printOnFailure('${game.time} ${game.score}');
          // ignore: avoid_print
          print('${spec.title} L$level ${size.width.round()}: '
              '${game.time.round()}s score ${game.score} '
              'over ${game.over} ${game.outcome0} '
              '${game.hud.map((h) => '${h.label}=${h.value}').join(' ')}');
        });
      }
    }

    test('${spec.title} ends when nobody types', () {
      final game = spec.create(0);
      if (spec.title == 'Car Race') return; // waits for the player
      play(game, cps: 0, seconds: 200);
      expect(game.over, isTrue);
      expect(game.outcome, isNotEmpty);
    });
  }

  testWidgets('results show after a game', (tester) async {
    await open(tester, ArcadeScreen(arcadeGames.last), sizes['phone']!);
    await tester.ensureVisible(find.text('Start'));
    await tester.tap(find.text('Start'));
    for (var i = 0; i < 900 && find.text('Play again').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('The alarm went off'), findsOneWidget);
    expect(find.text('Play again'), findsOneWidget);
  });
}

extension on ArcadeGame {
  String get outcome0 => over ? outcome : '-';
}
