import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/keyboard_layout.dart';
import '../theme/app_theme.dart';
import 'hand_guide.dart';

enum _Layer { letters, symbols, more }

class _Key {
  final String id;
  final Rect rect; // in key units, ten units per row
  const _Key(this.id, this.rect);
  bool get isChar => id.length == 1;
}

/// On-screen keyboard for phones and tablets.
///
/// The system keyboard is avoided on purpose: its autocorrect, suggestions and
/// swipe input rewrite text, and it reports edits rather than key presses.
/// Keys fire on touch-down and several fingers can overlap, so fast two-thumb
/// typing does not drop letters.
class TouchKeyboard extends StatefulWidget {
  const TouchKeyboard({
    super.key,
    required this.hint,
    required this.onChar,
    required this.onBackspace,
    this.dark = false,
    this.showHint = false,
    this.showHands = false,
  });

  final ValueListenable<KeyHint> hint;
  final ValueChanged<String> onChar;
  final VoidCallback onBackspace;
  final bool dark;

  /// Highlight the next key.
  final bool showHint;
  final bool showHands;

  @override
  State<TouchKeyboard> createState() => _TouchKeyboardState();
}

class _TouchKeyboardState extends State<TouchKeyboard> {
  static final _layouts = {
    _Layer.letters: _layout(['qwertyuiop', 'asdfghjkl', 'zxcvbnm'], '123'),
    _Layer.symbols: _layout(['1234567890', '@#\$%&-+=()', '*"\':;!?'], 'abc'),
    _Layer.more: _layout(['~`|[]{}<>^', '_\\-+=/:;"!', '(),*&%@'], 'abc'),
  };

  static List<_Key> _layout(List<String> rows, String toggle) {
    final keys = <_Key>[];
    for (var y = 0; y < 3; y++) {
      var x = (10 - rows[y].length) / 2;
      for (final c in rows[y].split('')) {
        keys.add(_Key(c, Rect.fromLTWH(x, y.toDouble(), 1, 1)));
        x++;
      }
    }
    return [
      ...keys,
      _Key(toggle == '123' ? 'shift' : 'more', const Rect.fromLTWH(0, 2, 1.5, 1)),
      const _Key('backspace', Rect.fromLTWH(8.5, 2, 1.5, 1)),
      _Key(toggle, const Rect.fromLTWH(0, 3, 1.5, 1)),
      const _Key(',', Rect.fromLTWH(1.5, 3, 1, 1)),
      const _Key(' ', Rect.fromLTWH(2.5, 3, 5, 1)),
      const _Key('.', Rect.fromLTWH(7.5, 3, 1, 1)),
      _Key(toggle == '123' ? "'" : '/', const Rect.fromLTWH(8.5, 3, 1.5, 1)),
    ];
  }

  _Layer _layer = _Layer.letters;
  bool _shift = false, _caps = false;
  DateTime _lastShift = DateTime(0);
  final Map<int, _Key> _pressed = {};
  Timer? _repeat;
  Size _unit = const Size(36, 50);

  List<_Key> get _keys => _layouts[_layer]!;

  @override
  void initState() {
    super.initState();
    widget.hint.addListener(_followHint);
    _followHint();
  }

  @override
  void didUpdateWidget(TouchKeyboard old) {
    super.didUpdateWidget(old);
    if (old.hint != widget.hint) {
      old.hint.removeListener(_followHint);
      widget.hint.addListener(_followHint);
      _followHint();
    }
  }

  @override
  void dispose() {
    widget.hint.removeListener(_followHint);
    _repeat?.cancel();
    super.dispose();
  }

  /// Brings up the layer (and Shift) that holds the next character, so numbers
  /// and symbols do not need extra taps in the middle of a run.
  void _followHint() {
    final c = widget.hint.value.char;
    var layer = _Layer.letters;
    var shift = _caps;
    if (c != null) {
      final lower = c.toLowerCase();
      bool has(_Layer l, String s) => _layouts[l]!.any((k) => k.id == s);
      if (has(_Layer.letters, lower)) {
        shift = shift || c != lower;
      } else {
        layer = has(_Layer.symbols, c) ? _Layer.symbols : _Layer.more;
      }
    }
    if (layer != _layer || shift != _shift) {
      if (mounted) {
        setState(() {
          _layer = layer;
          _shift = shift;
        });
      }
    }
  }

  void _down(PointerDownEvent e) {
    final key = _hit(e.localPosition);
    setState(() => _pressed[e.pointer] = key);
    HapticFeedback.selectionClick();
    switch (key.id) {
      case 'shift':
        final now = DateTime.now();
        final quick = now.difference(_lastShift).inMilliseconds < 320;
        _lastShift = now;
        setState(() {
          _caps = quick && !_caps;
          _shift = _caps || !_shift;
        });
      case 'backspace':
        widget.onBackspace();
        _repeat?.cancel();
        _repeat = Timer(const Duration(milliseconds: 380), () {
          _repeat = Timer.periodic(const Duration(milliseconds: 60),
              (_) => widget.onBackspace());
        });
      case '123' || 'more':
        setState(() => _layer =
            _layer == _Layer.symbols ? _Layer.more : _Layer.symbols);
      case 'abc':
        setState(() => _layer = _Layer.letters);
      default:
        widget.onChar(
            _shift && _layer == _Layer.letters ? key.id.toUpperCase() : key.id);
        if (_shift && !_caps && widget.hint.value.char == null) {
          setState(() => _shift = false);
        }
    }
  }

  void _up(PointerEvent e) {
    final key = _pressed.remove(e.pointer);
    if (key?.id == 'backspace') _repeat?.cancel();
    if (mounted) setState(() {});
  }

  /// Touches in the gaps between keys go to the nearest one.
  _Key _hit(Offset p) {
    final at = Offset(p.dx / _unit.width, p.dy / _unit.height);
    _Key best = _keys.first;
    var bestDistance = double.infinity;
    for (final k in _keys) {
      final dx = max(0.0, max(k.rect.left - at.dx, at.dx - k.rect.right));
      final dy = max(0.0, max(k.rect.top - at.dy, at.dy - k.rect.bottom));
      final d = dx * dx + dy * dy * 4;
      if (d < bestDistance) {
        bestDistance = d;
        best = k;
      }
    }
    return best;
  }

  Offset _center(String id) {
    final r = _layouts[_Layer.letters]!
        .firstWhere((k) => k.id == id, orElse: () => _keys.first)
        .rect;
    return Offset(r.center.dx * _unit.width, r.center.dy * _unit.height);
  }

  Widget _hands(KeyHint h) {
    final home = homeTips((id) => id == ';'
        // There is no semicolon here; the little finger rests past L.
        ? _center('l') + Offset(_unit.width * .85, 0)
        : _center(id));
    final stroke = UsKeyboard.strokeFor(h.char);
    final shifted = h.char != null && h.char != h.char!.toLowerCase();
    return HandsOverlay(
      home: home,
      unit: _unit,
      dark: widget.dark,
      targets: {
        if (stroke != null && _layer == _Layer.letters)
          stroke.key.finger: stroke.key.id == ' '
              ? home[Finger.rightThumb]!
              : _center(stroke.key.id),
        if (shifted && _layer == _Layer.letters && !stroke!.key.finger.isLeft)
          Finger.leftPinky: _center('shift'),
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final landscape = screen.height < 480;
    final rowHeight = landscape ? 38.0 : (screen.height * .068).clamp(44.0, 58.0);
    return Container(
      width: double.infinity,
      color: widget.dark ? const Color(0xFF141A2C) : const Color(0xFFDFE4EF),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (widget.showHands && !landscape)
                ValueListenableBuilder(
                    valueListenable: widget.hint,
                    builder: (_, h, _) => Container(
                        color: AppTheme.surface,
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: FingerInstruction(char: h.char))),
              Padding(
                padding: const EdgeInsets.fromLTRB(3, 5, 3, 5),
                child: LayoutBuilder(builder: (context, box) {
                  _unit = Size(box.maxWidth / 10, rowHeight);
                  return SizedBox(
                    height: rowHeight * 4,
                    child: Listener(
                      behavior: HitTestBehavior.opaque,
                      onPointerDown: _down,
                      onPointerUp: _up,
                      onPointerCancel: _up,
                      child: ValueListenableBuilder(
                        valueListenable: widget.hint,
                        builder: (_, h, _) => Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned.fill(
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: _TouchPainter(
                                    keys: _keys,
                                    pressed: _pressed.values.toSet(),
                                    unit: _unit,
                                    shift: _shift && _layer == _Layer.letters,
                                    caps: _caps,
                                    dark: widget.dark,
                                    lit: widget.showHint
                                        ? h.char?.toLowerCase()
                                        : null,
                                    wrong: h.wrong,
                                  ),
                                ),
                              ),
                            ),
                            if (widget.showHands)
                              Positioned.fill(child: _hands(h)),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _TouchPainter extends CustomPainter {
  _TouchPainter({
    required this.keys,
    required this.pressed,
    required this.unit,
    required this.shift,
    required this.caps,
    required this.dark,
    required this.lit,
    required this.wrong,
  });

  final List<_Key> keys;
  final Set<_Key> pressed;
  final Size unit;
  final bool shift, caps, dark, wrong;
  final String? lit;

  static final Map<(String, double, Color), TextPainter> _labels = {};

  void _text(Canvas canvas, String s, double size, Offset at, Color color) {
    final tp = _labels[(s, size, color)] ??= TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(
              fontSize: size, color: color, fontWeight: FontWeight.w500)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  }

  void _icon(Canvas canvas, IconData icon, Offset at, Color color) {
    final key = ('icon${icon.codePoint}', 22.0, color);
    final tp = _labels[key] ??= TextPainter(
      text: TextSpan(
          text: String.fromCharCode(icon.codePoint),
          style: TextStyle(
              fontSize: 22,
              color: color,
              fontFamily: icon.fontFamily,
              package: icon.fontPackage)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (_labels.length > 400) _labels.clear();
    final face = dark ? const Color(0xFF313A56) : Colors.white;
    final special = dark ? const Color(0xFF232B43) : const Color(0xFFC3CBDC);
    final ink = dark ? Colors.white : AppTheme.textPrimary;
    final fontSize = min(24.0, unit.height * .46);

    for (final k in keys) {
      final r = _rect(k);
      final down = pressed.contains(k);
      final on = lit != null && k.id == lit;
      final active = k.id == 'shift' && shift;
      final fill = on
          ? (wrong ? AppTheme.error : AppTheme.primary)
          : active
              ? (dark ? AppTheme.primaryDim : Colors.white)
              : k.isChar
                  ? face
                  : special;
      canvas.drawRRect(
          r.shift(const Offset(0, 1.2)),
          Paint()
            ..color = dark ? const Color(0x66000000) : const Color(0x33203050));
      canvas.drawRRect(
          r,
          Paint()
            ..color = down ? Color.lerp(fill, AppTheme.primary, .3)! : fill);

      final color = on
          ? Colors.white
          : active && dark
              ? AppTheme.textPrimary
              : ink;
      switch (k.id) {
        case 'shift':
          _icon(
              canvas,
              caps ? Icons.keyboard_capslock : Icons.arrow_upward_rounded,
              r.center,
              color);
        case 'backspace':
          _icon(canvas, Icons.backspace_outlined, r.center, color);
        case '123':
          _text(canvas, '123', 15, r.center, color);
        case 'more':
          _text(canvas, '#+=', 15, r.center, color);
        case 'abc':
          _text(canvas, 'ABC', 15, r.center, color);
        case ' ':
          _text(canvas, 'space', 14, r.center, color);
        default:
          _text(canvas, shift ? k.id.toUpperCase() : k.id, fontSize, r.center,
              color);
      }
    }

    // Enlarged copy of the pressed key, above the finger covering it.
    for (final k in pressed) {
      if (!k.isChar || k.id == ' ') continue;
      final r = _rect(k);
      final width = r.width + 14;
      final left = (r.center.dx - width / 2).clamp(0.0, size.width - width);
      final popup = RRect.fromRectAndRadius(
          Rect.fromLTWH(left, r.top - unit.height * .98, width, unit.height),
          const Radius.circular(9));
      canvas.drawShadow(Path()..addRRect(popup), Colors.black, 3, false);
      canvas.drawRRect(popup, Paint()..color = face);
      _text(canvas, shift ? k.id.toUpperCase() : k.id, fontSize * 1.35,
          popup.center, ink);
    }
  }

  RRect _rect(_Key k) => RRect.fromLTRBR(
      k.rect.left * unit.width + 2.5,
      k.rect.top * unit.height + 3.5,
      k.rect.right * unit.width - 2.5,
      k.rect.bottom * unit.height - 3.5,
      const Radius.circular(6));

  @override
  bool shouldRepaint(_TouchPainter old) => true;
}
