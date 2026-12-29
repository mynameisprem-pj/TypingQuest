import 'package:flutter/material.dart';
import '../games/car_race.dart';
import '../games/code_breaker.dart';
import '../games/deep_sea_diver.dart';
import '../games/ninja_fruit.dart';
import '../games/space_shooter.dart';
import '../games/typing_knight.dart';
import '../games/word_rain.dart';
import '../games/word_tsunami.dart';
import '../games/zombie_survival.dart';
import '../games/word_rain_skin.dart';
import 'arcade_screen.dart';

List<String> _keys(String name) =>
    ['${name}_hs_easy', '${name}_hs_medium', '${name}_hs_hard'];

final wordRainSpec = ArcadeSpec(
  title: 'Word Rain',
  tagline: 'Clear the falling words before they land.',
  icon: Icons.water_drop_rounded,
  accent: const Color(0xFF4C6EF5),
  dark: false,
  skin: const WordRainSkin(),
  howTo: const [
    'Type the first letter to pick a word, then finish it.',
    'Low words are worth more. Three that land end the game.',
  ],
  scoreKeys: const [
    'word_rain_highscore_easy',
    'word_rain_highscore_medium',
    'word_rain_highscore_hard',
  ],
  create: WordRain.new,
);

/// Every game in the hub, in display order.
final List<ArcadeSpec> arcadeGames = [
  ArcadeSpec(
    title: 'Space Shooter',
    tagline: 'Shoot down ships by typing their words.',
    icon: Icons.rocket_launch_rounded,
    accent: const Color(0xFF4DABF7),
    levels: const ['Cadet', 'Pilot', 'Commander'],
    howTo: const [
      'Every letter fires a shot. The last letter destroys the ship.',
      'After ten ships a boss arrives with a full sentence.',
      'Each ship that reaches the ground costs a life.',
    ],
    scoreKeys: const [
      'space_shooter_hs_cadet',
      'space_shooter_hs_pilot',
      'space_shooter_hs_commander',
    ],
    create: SpaceShooter.new,
  ),
  ArcadeSpec(
    title: 'Zombie Survival',
    tagline: 'Hold the base as the waves get faster.',
    icon: Icons.shield_moon_rounded,
    accent: const Color(0xFF94D82D),
    howTo: const [
      'Type a word to stop the zombie carrying it.',
      '"freeze" stops them all for a moment, "bomb" clears the weak ones.',
      'Zombies that reach the base damage it.',
    ],
    scoreKeys: _keys('zombie'),
    create: ZombieSurvival.new,
  ),
  ArcadeSpec(
    title: 'Typing Knight',
    tagline: 'Defend the castle from soldiers and a dragon.',
    icon: Icons.castle_rounded,
    accent: const Color(0xFFFFC078),
    levels: const ['Squire', 'Knight', 'Legend'],
    howTo: const [
      'Type words to defeat enemies and single letters to cut fireballs.',
      'Armoured enemies need their word twice.',
      'The dragon needs a whole phrase, and mistakes hurt the castle.',
    ],
    scoreKeys: const ['knight_hs_squire', 'knight_hs_knight', 'knight_hs_legend'],
    create: TypingKnight.new,
  ),
  ArcadeSpec(
    title: 'Ninja Fruit',
    tagline: 'Slice fruit in the air by typing its word.',
    icon: Icons.content_cut_rounded,
    accent: const Color(0xFFFF8787),
    howTo: const [
      'Finish the word before the fruit drops, or lose a life.',
      'Bombs carry one letter with a red border. Leave them alone.',
    ],
    scoreKeys: _keys('ninja_fruit'),
    create: NinjaFruit.new,
  ),
  ArcadeSpec(
    title: 'Car Race',
    tagline: 'Type the passage to out-drive three rivals.',
    icon: Icons.directions_car_rounded,
    accent: const Color(0xFF69DB7C),
    howTo: const [
      'Your car moves with every correct letter, spaces included.',
      'A wrong key stops the car until you type the right one.',
      'Rivals drive at a set typing speed that depends on the level.',
    ],
    scoreKeys: _keys('car_race'),
    create: CarRace.new,
  ),
  ArcadeSpec(
    title: 'Deep Sea Diver',
    tagline: 'Collect treasure without running out of air.',
    icon: Icons.scuba_diving_rounded,
    accent: const Color(0xFF66D9E8),
    howTo: const [
      'Type the words on chests to collect them.',
      'Air always runs down. Air tanks give 45% back.',
      'Type a shark\'s word before it reaches you.',
    ],
    scoreKeys: _keys('deep_sea'),
    create: DeepSeaDiver.new,
  ),
  ArcadeSpec(
    title: 'Word Tsunami',
    tagline: 'Push the wave back from the town.',
    icon: Icons.tsunami_rounded,
    accent: const Color(0xFF74C0FC),
    howTo: const [
      'Three words are open at a time. Type them in any order.',
      'Each word pushes the water back, long ones further.',
      'Mistakes let it closer. Every wave is stronger than the last.',
    ],
    scoreKeys: _keys('tsunami'),
    create: WordTsunami.new,
  ),
  ArcadeSpec(
    title: 'Code Breaker',
    tagline: 'Enter exact codes before the alarm goes off.',
    icon: Icons.lock_open_rounded,
    accent: const Color(0xFFB197FC),
    howTo: const [
      'Codes mix letters and digits, plus capitals and symbols from Medium.',
      'A wrong key costs 1.5 seconds.',
      'Running out of time costs a life.',
    ],
    scoreKeys: _keys('code_breaker'),
    create: CodeBreaker.new,
  ),
];
