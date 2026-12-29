import 'dart:math';
import 'package:flutter/foundation.dart';

/// What happened to a keystroke, so the UI can pick a sound or animation.
enum KeyOutcome { ignored, correct, wrong }

/// One second of a finished test.
class ResultSample {
  /// End of the bucket, in seconds from the first keystroke.
  final double second;

  /// Net WPM from the start of the test up to [second].
  final double wpm;

  /// Speed of every keystroke made inside this second alone.
  final double raw;
  final int errors;
  const ResultSample(this.second, this.wpm, this.raw, this.errors);
}

/// The numbers shown on the results dashboard. Definitions follow Monkeytype:
///
/// * **wpm** – characters in correctly typed words (spaces included) / 5 / min
/// * **raw** – every keystroke, right or wrong / 5 / min
/// * **accuracy** – correct keystrokes / all keystrokes (fixing a typo does not
///   erase it)
/// * **consistency** – how even the per-second raw speed was, 0–100
class TypingResult {
  final double wpm, raw, accuracy, consistency, seconds;
  final int correctChars, incorrectChars, extraChars, missedChars;
  final List<ResultSample> samples;

  /// Expected character → number of times it was mistyped.
  final Map<String, int> missedKeys;

  const TypingResult({
    required this.wpm,
    required this.raw,
    required this.accuracy,
    required this.consistency,
    required this.seconds,
    required this.correctChars,
    required this.incorrectChars,
    required this.extraChars,
    required this.missedChars,
    required this.samples,
    required this.missedKeys,
  });

  int get wordsTyped => correctChars ~/ 5;
}

class _Keystroke {
  final int ms;
  final bool correct;
  final int netChars; // correct-word characters after this keystroke
  const _Keystroke(this.ms, this.correct, this.netChars);
}

/// Word-based typing test. Holds all test state; widgets only render it.
class TypingEngine extends ChangeNotifier {
  TypingEngine({
    required List<String> words,
    this.breaksAfter = const {},
    this.stopOnError = false,
    int Function()? clock,
  })  : assert(words.isNotEmpty),
        words = List.of(words),
        typed = [''] {
    _clock = clock ?? () => _watch.elapsedMilliseconds;
  }

  factory TypingEngine.fromText(
    String text, {
    bool stopOnError = false,
    int Function()? clock,
  }) {
    final words = <String>[];
    final breaks = <int>{};
    for (final line in toTypeable(text).split(RegExp(r'[\r\n]+'))) {
      final lineWords = line.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
      if (lineWords.isEmpty) continue;
      if (words.isNotEmpty) breaks.add(words.length - 1);
      words.addAll(lineWords);
    }
    return TypingEngine(
      words: words,
      breaksAfter: breaks,
      stopOnError: stopOnError,
      clock: clock,
    );
  }

  /// Swaps typographic characters that keyboards cannot produce (pasted curly
  /// quotes, long dashes, ellipses) for their plain equivalents.
  static String toTypeable(String text) => text
      .replaceAll(RegExp('[\u2018\u2019\u201A\u2032]'), "'")
      .replaceAll(RegExp('[\u201C\u201D\u201E\u2033]'), '"')
      .replaceAll(RegExp('[\u2010-\u2015\u2212]'), '-')
      .replaceAll('\u2026', '...')
      .replaceAll(RegExp('[\u200B-\u200D\uFEFF]'), '')
      .replaceAll('\u00A0', ' ');

  /// Letters accepted past the end of a word before input is dropped.
  static const maxExtra = 10;

  final List<String> words;

  /// Word indexes followed by a line break.
  final Set<int> breaksAfter;

  /// When true a wrong key is counted but the cursor stays put (lessons).
  /// When false mistakes are typed through and can be corrected.
  final bool stopOnError;

  /// What was typed for each word so far; the last entry is the current word.
  final List<String> typed;

  final Stopwatch _watch = Stopwatch();
  late final int Function() _clock;
  final List<_Keystroke> _log = [];
  final Map<String, int> _missed = {};
  int _startMs = 0, _endMs = 0;
  int _committed = 0; // net characters from completed, correct words
  int _correctKeys = 0, _wrongKeys = 0;

  bool started = false;
  bool finished = false;
  bool lastWasWrong = false;
  bool _endedEarly = false;

  int get wordIndex => typed.length - 1;
  String get currentTarget => words[wordIndex];
  String get currentTyped => typed.last;
  bool get _onLastWord => wordIndex == words.length - 1;
  int get wordsLeft => words.length - typed.length;

  int get elapsedMs =>
      !started ? 0 : (finished ? _endMs : _clock()) - _startMs;

  /// Next character to press, or null when the text is complete.
  String? get nextChar {
    if (finished) return null;
    if (currentTyped.length < currentTarget.length) {
      return currentTarget[currentTyped.length];
    }
    return _onLastWord ? null : ' ';
  }

  int get _netChars =>
      _committed +
      (currentTarget.startsWith(currentTyped) ? currentTyped.length : 0);

  static double _toWpm(num chars, num ms) =>
      ms <= 0 ? 0 : chars / 5 / (ms / 60000);

  /// Live speed; held at zero for the first second, where it is meaningless.
  double get liveWpm =>
      elapsedMs < 1000 ? 0 : _toWpm(_netChars, elapsedMs);

  double get accuracy {
    final total = _correctKeys + _wrongKeys;
    return total == 0 ? 100 : _correctKeys / total * 100;
  }

  /// Fraction of the text passed so far.
  double get progress => finished ? 1 : textProgress;

  /// As [progress], but keeps the position at which a test was cut off.
  double get textProgress {
    var done = 0, total = 0;
    for (var i = 0; i < words.length; i++) {
      total += words[i].length + 1;
      if (i < wordIndex) done += words[i].length + 1;
    }
    done += min(currentTyped.length, currentTarget.length);
    return min(1, done / (total - 1));
  }

  void addWords(Iterable<String> more) => words.addAll(more);

  /// Starts the clock. Typing does this by itself; races call it so everyone
  /// is timed from the same moment.
  void begin() {
    if (started) return;
    started = true;
    _watch.start();
    _startMs = _clock();
  }

  KeyOutcome typeChar(String input) {
    if (finished || input.isEmpty) return KeyOutcome.ignored;
    final char = input == '\n' || input == '\r' ? ' ' : input;
    // Control characters (Tab, Esc, Ctrl combinations) are not typing.
    if (char.length == 1 && char.codeUnitAt(0) < 32) return KeyOutcome.ignored;
    if (char == ' ' && currentTyped.isEmpty) return KeyOutcome.ignored;

    begin();

    final target = currentTarget;
    final pos = currentTyped.length;
    final expected = pos < target.length ? target[pos] : ' ';
    final correct =
        char == ' ' ? currentTyped == target : char == expected;

    if (!correct) _missed.update(expected, (n) => n + 1, ifAbsent: () => 1);

    if (correct || !stopOnError) {
      if (char == ' ') {
        // A correct last word ends the test by itself, so a space here means
        // the player is giving up on fixing it.
        if (_onLastWord) {
          _record(false);
          _endedEarly = true;
          finish();
          return KeyOutcome.wrong;
        }
        if (correct) _committed += target.length + 1;
        typed.add('');
      } else if (pos < target.length + maxExtra) {
        typed[wordIndex] = currentTyped + char;
      }
    }

    _record(correct);
    if (_onLastWord && currentTyped == currentTarget) {
      finish();
    } else {
      notifyListeners();
    }
    return correct ? KeyOutcome.correct : KeyOutcome.wrong;
  }

  void _record(bool correct) {
    correct ? _correctKeys++ : _wrongKeys++;
    lastWasWrong = !correct;
    _log.add(_Keystroke(elapsedMs, correct, _netChars));
  }

  void backspace({bool wholeWord = false}) {
    if (finished) return;
    lastWasWrong = false;
    if (currentTyped.isNotEmpty) {
      typed[wordIndex] = wholeWord
          ? ''
          : currentTyped.substring(0, currentTyped.length - 1);
    } else if (wordIndex > 0 && typed[wordIndex - 1] != words[wordIndex - 1]) {
      // Only a mistyped word can be reopened.
      typed.removeLast();
      if (wholeWord) typed[wordIndex] = '';
    }
    notifyListeners();
  }

  /// Ends the test. A timed test passes its exact length in [atMs].
  void finish({int? atMs}) {
    if (finished) return;
    _endMs = _startMs + (atMs ?? (started ? _clock() - _startMs : 0));
    finished = true;
    _watch.stop();
    notifyListeners();
  }

  TypingResult result() {
    final ms = elapsedMs;
    var correct = 0, incorrect = 0, extra = 0, missed = 0;
    for (var i = 0; i < typed.length; i++) {
      final want = words[i], got = typed[i];
      final shared = min(want.length, got.length);
      for (var c = 0; c < shared; c++) {
        want[c] == got[c] ? correct++ : incorrect++;
      }
      extra += max(0, got.length - want.length);
      // When time runs out the rest of the current word was never reached, so
      // only words the player left with a space can have missed characters.
      final left = i < wordIndex;
      if (left || _endedEarly) missed += max(0, want.length - got.length);
      if (left && got == want) correct++; // the space
    }
    if (stopOnError) incorrect = _wrongKeys;

    final samples = _samples(ms);
    return TypingResult(
      wpm: _toWpm(_netChars, ms),
      raw: _toWpm(_correctKeys + _wrongKeys, ms),
      accuracy: accuracy,
      consistency: consistencyOf([for (final s in samples) s.raw]),
      seconds: ms / 1000,
      correctChars: correct,
      incorrectChars: incorrect,
      extraChars: extra,
      missedChars: missed,
      samples: samples,
      missedKeys: Map.unmodifiable(_missed),
    );
  }

  List<ResultSample> _samples(int ms) {
    final out = <ResultSample>[];
    var k = 0, net = 0;
    for (var from = 0; from < ms; from += 1000) {
      final to = min(from + 1000, ms);
      final isLast = to == ms;
      var keys = 0, errors = 0;
      while (k < _log.length && (_log[k].ms < to || isLast)) {
        keys++;
        if (!_log[k].correct) errors++;
        net = _log[k].netChars;
        k++;
      }
      final span = to - from;
      // A sliver of a second gives a wild rate; fold its errors backwards.
      if (span < 500 && out.isNotEmpty) {
        final p = out.removeLast();
        out.add(ResultSample(to / 1000, _toWpm(net, to), p.raw, p.errors + errors));
      } else {
        out.add(ResultSample(
            to / 1000, _toWpm(net, to), _toWpm(keys, span), errors));
      }
    }
    return out;
  }

  /// Maps the coefficient of variation onto 0–100 (Monkeytype's curve).
  @visibleForTesting
  static double consistencyOf(List<double> values) {
    if (values.isEmpty) return 0;
    final mean = values.reduce((a, b) => a + b) / values.length;
    if (mean == 0) return 0;
    final variance =
        values.map((v) => pow(v - mean, 2)).reduce((a, b) => a + b) /
            values.length;
    final cov = sqrt(variance) / mean;
    final x = cov + pow(cov, 3) / 3 + pow(cov, 5) / 5;
    final tanh = (exp(2 * x) - 1) / (exp(2 * x) + 1);
    return tanh.isNaN ? 0 : 100 * (1 - tanh);
  }
}
