import 'dart:ui';
import '../theme/app_theme.dart';

enum Finger {
  leftPinky,
  leftRing,
  leftMiddle,
  leftIndex,
  leftThumb,
  rightThumb,
  rightIndex,
  rightMiddle,
  rightRing,
  rightPinky;

  bool get isLeft => index <= leftThumb.index;

  String get label => switch (this) {
        leftPinky => 'Left little finger',
        leftRing => 'Left ring finger',
        leftMiddle => 'Left middle finger',
        leftIndex => 'Left index finger',
        leftThumb || rightThumb => 'Thumb',
        rightIndex => 'Right index finger',
        rightMiddle => 'Right middle finger',
        rightRing => 'Right ring finger',
        rightPinky => 'Right little finger',
      };

  Color get color => switch (this) {
        leftPinky || rightPinky => AppTheme.fingerPinky,
        leftRing || rightRing => AppTheme.fingerRing,
        leftMiddle || rightMiddle => AppTheme.fingerMiddle,
        leftIndex || rightIndex => AppTheme.fingerIndex,
        leftThumb || rightThumb => AppTheme.fingerThumb,
      };
}

/// The key to press next, and whether the last attempt at it was wrong.
class KeyHint {
  final String? char;
  final bool wrong;
  const KeyHint(this.char, {this.wrong = false});
  static const none = KeyHint(null);

  @override
  bool operator ==(Object other) =>
      other is KeyHint && other.char == char && other.wrong == wrong;
  @override
  int get hashCode => Object.hash(char, wrong);
}

/// One physical key, positioned in key units (1 unit = one letter key).
class KeyDef {
  final String id;
  final String label;
  final String? shifted;
  final Finger finger;
  final Rect rect;
  const KeyDef(this.id, this.label, this.shifted, this.finger, this.rect);
}

class KeyStroke {
  final KeyDef key;
  final bool shift;
  const KeyStroke(this.key, this.shift);
}

/// US QWERTY keyboard with the standard touch-typing finger assignment.
abstract final class UsKeyboard {
  static const double width = 15;
  static const int rows = 5;

  static final List<KeyDef> keys = _build();
  static final Map<String, KeyStroke> _strokes = _index();
  static final KeyDef leftShift = keys.firstWhere((k) => k.id == 'lshift');
  static final KeyDef rightShift = keys.firstWhere((k) => k.id == 'rshift');

  static KeyStroke? strokeFor(String? char) => _strokes[char];

  /// Shift is held by the hand that is not pressing the key.
  static KeyDef shiftFor(KeyDef key) =>
      key.finger.isLeft ? rightShift : leftShift;

  static const _fingers = {
    Finger.leftPinky: '`1qaz',
    Finger.leftRing: '2wsx',
    Finger.leftMiddle: '3edc',
    Finger.leftIndex: '45rtfgvb',
    Finger.rightIndex: '67yuhjnm',
    Finger.rightMiddle: '8ik,',
    Finger.rightRing: '9ol.',
    Finger.rightPinky: "0-=p[]\\;'/",
  };

  static Finger fingerFor(String id) => _fingers.entries
      .firstWhere((e) => e.value.contains(id),
          orElse: () => const MapEntry(Finger.rightPinky, ''))
      .key;

  static List<KeyDef> _build() {
    final out = <KeyDef>[];
    void row(int y, List<Object> spec) {
      var x = 0.0;
      for (final s in spec) {
        if (s is (String, String, double, Finger)) {
          out.add(KeyDef(s.$1, s.$2, null, s.$4,
              Rect.fromLTWH(x, y.toDouble(), s.$3, 1)));
          x += s.$3;
        } else if (s is (String, String)) {
          for (var i = 0; i < s.$1.length; i++) {
            final id = s.$1[i];
            // Letters show one capital; other keys show both characters.
            final letter = RegExp('[a-z]').hasMatch(id);
            final w = id == '\\' ? 1.5 : 1.0;
            out.add(KeyDef(id, letter ? id.toUpperCase() : id, s.$2[i],
                fingerFor(id), Rect.fromLTWH(x, y.toDouble(), w, 1)));
            x += w;
          }
        }
      }
    }

    row(0, [
      ('`1234567890-=', '~!@#\$%^&*()_+'),
      ('backspace', 'Back', 2.0, Finger.rightPinky),
    ]);
    row(1, [
      ('tab', 'Tab', 1.5, Finger.leftPinky),
      ('qwertyuiop[]\\', 'QWERTYUIOP{}|'),
    ]);
    row(2, [
      ('caps', 'Caps', 1.75, Finger.leftPinky),
      ("asdfghjkl;'", 'ASDFGHJKL:"'),
      ('enter', 'Enter', 2.25, Finger.rightPinky),
    ]);
    row(3, [
      ('lshift', 'Shift', 2.25, Finger.leftPinky),
      ('zxcvbnm,./', 'ZXCVBNM<>?'),
      ('rshift', 'Shift', 2.75, Finger.rightPinky),
    ]);
    out.add(const KeyDef(
        ' ', 'Space', null, Finger.rightThumb, Rect.fromLTWH(3.75, 4, 6.25, 1)));
    return out;
  }

  static Map<String, KeyStroke> _index() => {
        for (final k in keys)
          if (k.id.length == 1) ...{
            k.id: KeyStroke(k, false),
            if (k.shifted != null) k.shifted!: KeyStroke(k, true),
          },
      };
}
