PREVIOUS VERSION: https://github.com/mynameisprem-pj/Type-In-Time

<img width="1024" height="766" alt="TypingQuest - Brave 4_24_2026 1_06_32 PM" src="https://github.com/user-attachments/assets/2e9f57f6-5131-47ad-b953-70532bcc5678" />
# TypingQuest

A typing trainer with guided lessons, speed tests, detailed results, local network races and nine typing games. Works with a hardware keyboard and, on phones and tablets, with a built-in touch keyboard.

## Live Demo
- https://typing-quest-xi.vercel.app/

## Features

### Typing tests

- Forgiving engine: mistakes stay visible and can be corrected with Backspace, or Ctrl+Backspace for a whole word
- Results page with WPM, raw WPM, accuracy, consistency, character counts, most-missed keys and a chart of speed and errors over time
- Tab restarts, Esc leaves

| Mode | Description |
|---|---|
| Solo practice | 300 levels in three difficulties, each with a time limit. Passing needs at least 75% accuracy |
| Timed challenge | 15, 30, 60, 120 or 300 seconds, or any custom length |
| Custom text | Practise with any text you paste |

### Lessons

- Six courses: home row, top row, bottom row, numbers, symbols and speed
- Hands drawn over the on-screen keyboard show which finger presses the next key, Shift included
- The cursor waits until the right key is pressed

### Games

| Game | Goal |
|---|---|
| Word Rain | Clear falling words before they land |
| Space Shooter | Shoot down ships, with a boss sentence after every ten |
| Zombie Survival | Hold the base in three lanes against stronger waves |
| Typing Knight | Defend a castle from soldiers, fireballs and a dragon |
| Ninja Fruit | Slice fruit in the air and leave the bombs alone |
| Car Race | Type the passage to beat three rivals |
| Deep Sea Diver | Collect treasure, watch the air, drive off sharks |
| Word Tsunami | Push the wave back from the town |
| Code Breaker | Enter exact codes before the alarm goes off |

Each game has three levels, a pause menu, saved best scores and a results page.

### LAN race

- One player hosts, others join by IP address, up to 10 players
- **Finish race**: first to complete the text wins
- **Timed battle**: most words within the time limit wins
- Needs the desktop or mobile app. Browsers do not allow the direct connections it uses

### Profiles, achievements and statistics

- Several profiles on one device, each with its own progress and best scores
- WPM history, averages and time per mode

## Tech stack

| Layer | Technology |
|---|---|
| Framework | Flutter 3.x (Dart) |
| Storage | `shared_preferences` |
| Fonts | Google Fonts (Poppins and Inter) |
| Audio | `audioplayers` |
| Graphics | `CustomPainter`, no game engine |

## Getting started

Needs the [Flutter SDK](https://docs.flutter.dev/get-started/install), stable channel. Windows builds also need Visual Studio 2022 with "Desktop development with C++".

```bash
git clone https://github.com/mynameisprem-pj/typingquest.git
cd typingquest
flutter pub get
flutter run -d chrome     # or: -d windows, or a connected phone
```

```bash
flutter test
flutter build web --release
flutter build windows --release
```

## Project structure

```
lib/
├── core/        Typing engine and keyboard layout, independent of the UI
├── data/        Level texts, lessons, word bank
├── models/
├── services/    Profiles, progress, statistics, achievements, LAN, sound
├── theme/
├── widgets/     Typing surface, on-screen keyboards, hands, results dashboard
└── screens/
    ├── solo/ timed/ custom/ lessons/ lan/ stats/ achievements/ profile/ home/
    └── fun/
        ├── arcade/   Shell shared by all games: clock, input, menus, scores
        └── games/    Rules and drawing of each game
```

To add a game, extend `ArcadeGame` and list it in `lib/screens/fun/arcade/catalog.dart`.

## License

Open source and free to use for educational purposes.
