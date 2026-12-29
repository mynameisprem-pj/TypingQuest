import 'package:flutter_test/flutter_test.dart';
import 'package:typingquest/core/typing_engine.dart';

void main() {
  late int now;
  setUp(() => now = 0);

  TypingEngine engine(String text, {bool stopOnError = false}) =>
      TypingEngine.fromText(text, stopOnError: stopOnError, clock: () => now);

  void type(TypingEngine e, String text, {int msPerKey = 100}) {
    for (final c in text.split('')) {
      e.typeChar(c);
      now += msPerKey;
    }
  }

  test('a perfect run ends on the last letter', () {
    final e = engine('the cat');
    type(e, 'the ca');
    expect(e.nextChar, 't');
    now = 6000;
    e.typeChar('t');
    expect(e.finished, isTrue);
    final r = e.result();
    expect(r.seconds, 6);
    expect(r.wpm, closeTo(14, .001)); // 7 characters = 1.4 words in 6 s
    expect(r.raw, closeTo(14, .001));
    expect(r.accuracy, 100);
    expect(r.correctChars, 7);
    expect(e.progress, 1);
  });

  test('corrected typos cost accuracy but not wpm', () {
    final e = engine('ab');
    type(e, 'x');
    e.backspace();
    type(e, 'a');
    now = 6000;
    e.typeChar('b');
    final r = e.result();
    expect(r.wpm, closeTo(4, .001));
    expect(r.raw, closeTo(6, .001));
    expect(r.accuracy, closeTo(66.67, .01));
    expect(r.incorrectChars, 0);
    expect(r.missedKeys, {'a': 1});
  });

  test('counts incorrect, extra and missed characters', () {
    final e = engine('cat dog sun end');
    type(e, 'cxt dogs su end');
    expect(e.finished, isTrue);
    final r = e.result();
    expect(r.incorrectChars, 1);
    expect(r.extraChars, 1);
    expect(r.missedChars, 1);
    expect(r.correctChars, 2 + 3 + 2 + 3);
  });

  test('a wrong word earns no wpm', () {
    final e = engine('cat dog');
    type(e, 'cax do');
    now = 6000;
    e.typeChar('g');
    expect(e.result().wpm, closeTo(6, .001)); // only "dog"
  });

  test('space is ignored before a word is started', () {
    final e = engine('a b');
    expect(e.typeChar(' '), KeyOutcome.ignored);
    expect(e.started, isFalse);
  });

  test('space on an unfinished last word ends the test', () {
    final e = engine('one two');
    type(e, 'one tw ');
    expect(e.finished, isTrue);
    expect(e.result().missedChars, 1);
  });

  test('backspace reopens only a mistyped word', () {
    final e = engine('ab cd ef');
    type(e, 'ab ');
    e.backspace();
    expect(e.wordIndex, 1);
    type(e, 'cx ');
    e.backspace();
    expect(e.wordIndex, 1);
    expect(e.currentTyped, 'cx');
    e.backspace(wholeWord: true);
    expect(e.currentTyped, '');
  });

  test('extra letters are capped', () {
    final e = engine('a b');
    type(e, 'x' * 40);
    expect(e.currentTyped.length, 1 + TypingEngine.maxExtra);
  });

  test('stopOnError holds the cursor until the right key', () {
    final e = engine('ab', stopOnError: true);
    expect(e.typeChar('x'), KeyOutcome.wrong);
    expect(e.nextChar, 'a');
    type(e, 'ab');
    expect(e.finished, isTrue);
    expect(e.accuracy, closeTo(66.67, .01));
  });

  test('timed finish uses the exact duration and buckets by second', () {
    final e = engine('aaaa ' * 50);
    type(e, 'aaaa ' * 6); // 30 keys, 10 per second
    now = 3000;
    e.finish(atMs: 3000);
    final r = e.result();
    expect(r.seconds, 3);
    expect(r.samples.length, 3);
    expect(r.samples.every((s) => s.raw == 120), isTrue);
    expect(r.samples.last.wpm, closeTo(r.wpm, .001));
    expect(r.consistency, closeTo(100, .001));
  });

  test('finishing without typing gives zeros, not NaN', () {
    final e = engine('abc');
    e.finish(atMs: 60000);
    final r = e.result();
    expect(r.wpm, 0);
    expect(r.raw, 0);
    expect(r.consistency, 0);
  });

  test('line breaks become word boundaries', () {
    final e = engine('one two\n\nthree');
    expect(e.words, ['one', 'two', 'three']);
    expect(e.breaksAfter, {1});
  });
}
