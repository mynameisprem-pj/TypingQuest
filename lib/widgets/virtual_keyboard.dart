import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/keyboard_layout.dart';
import '../theme/app_theme.dart';
import 'hand_guide.dart';

/// Picture of a physical keyboard that shows which key comes next.
/// It scales to any width and never takes input itself.
class VirtualKeyboard extends StatelessWidget {
  const VirtualKeyboard({
    super.key,
    required this.hint,
    this.showHands = false,
    this.showFingerColors = true,
  });

  final ValueListenable<KeyHint> hint;
  final bool showHands;
  final bool showFingerColors;

  /// Room below the space bar for the palms, in key heights.
  static const _palmRoom = .75;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    return IgnorePointer(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        decoration: const BoxDecoration(
          color: AppTheme.surface,
          border: Border(top: BorderSide(color: AppTheme.cardBorder)),
        ),
        child: LayoutBuilder(builder: (context, box) {
          final rows = UsKeyboard.rows + (showHands ? _palmRoom : .2);
          final byHeight = screen.height * .42 / rows;
          final unit = min(min(box.maxWidth, 780) / UsKeyboard.width, byHeight);
          final size = Size(unit * UsKeyboard.width, unit * rows);
          Offset center(KeyDef k) => k.rect.center * unit;

          return Column(mainAxisSize: MainAxisSize.min, children: [
            if (showHands) ...[
              ValueListenableBuilder(
                  valueListenable: hint,
                  builder: (_, h, _) => FingerInstruction(char: h.char)),
              const SizedBox(height: 6),
            ],
            SizedBox.fromSize(
              size: size,
              child: ValueListenableBuilder(
                valueListenable: hint,
                builder: (_, h, _) {
                  final stroke = UsKeyboard.strokeFor(h.char);
                  final shift = stroke != null && stroke.shift
                      ? UsKeyboard.shiftFor(stroke.key)
                      : null;
                  return Stack(children: [
                    Positioned.fill(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          painter: _KeysPainter(
                            unit: unit,
                            lit: {?stroke?.key, ?shift},
                            wrong: h.wrong,
                            colors: showFingerColors,
                          ),
                        ),
                      ),
                    ),
                    if (showHands)
                      Positioned.fill(
                        child: HandsOverlay(
                          unit: Size.square(unit),
                          home: homeTips((id) =>
                              center(UsKeyboard.strokeFor(id)!.key)),
                          targets: {
                            if (shift != null) shift.finger: center(shift),
                            if (stroke != null)
                              stroke.key.finger: stroke.key.id == ' '
                                  ? homeTips((id) => center(
                                      UsKeyboard.strokeFor(id)!
                                          .key))[Finger.rightThumb]!
                                  : center(stroke.key),
                          },
                        ),
                      ),
                  ]);
                },
              ),
            ),
          ]);
        }),
      ),
    );
  }
}

class _KeysPainter extends CustomPainter {
  _KeysPainter({
    required this.unit,
    required this.lit,
    required this.wrong,
    required this.colors,
  });

  final double unit;
  final Set<KeyDef> lit;
  final bool wrong;
  final bool colors;

  @override
  void paint(Canvas canvas, Size size) {
    for (final key in UsKeyboard.keys) {
      final r = RRect.fromRectAndRadius(
        Rect.fromLTRB(key.rect.left * unit, key.rect.top * unit,
                key.rect.right * unit, key.rect.bottom * unit)
            .deflate(max(1.5, unit * .05)),
        Radius.circular(unit * .14),
      );
      final on = lit.contains(key);
      final tone = wrong ? AppTheme.error : AppTheme.primary;
      final special = key.id.length > 1;
      final fill = on
          ? tone
          : colors && !special
              ? Color.lerp(Colors.white, key.finger.color, .24)!
              : const Color(0xFFF1F3F9);
      canvas.drawRRect(r, Paint()..color = fill);
      canvas.drawRRect(
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = on
                ? tone
                : colors && !special
                    ? Color.lerp(AppTheme.cardBorder, key.finger.color, .6)!
                    : AppTheme.cardBorder);

      final ink = on ? Colors.white : AppTheme.textPrimary;
      if (special || key.id == ' ') {
        _text(canvas, key.label, unit * .25, r.center,
            on ? ink : AppTheme.textSecondary);
      } else if (key.label == key.id) {
        // Two characters on one key: shifted on top, plain below.
        _text(canvas, key.shifted!, unit * .28, r.center.translate(0, -unit * .19),
            ink);
        _text(canvas, key.id, unit * .3, r.center.translate(0, unit * .19), ink);
      } else {
        _text(canvas, key.label, unit * .36, r.center, ink);
        if (key.id == 'f' || key.id == 'j') {
          canvas.drawLine(
              Offset(r.center.dx - unit * .12, r.bottom - unit * .12),
              Offset(r.center.dx + unit * .12, r.bottom - unit * .12),
              Paint()
                ..color = ink
                ..strokeWidth = 1.5);
        }
      }
    }
  }

  void _text(Canvas canvas, String s, double size, Offset at, Color color) {
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: AppTheme.body(size, color: color, weight: FontWeight.w500)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  @override
  bool shouldRepaint(_KeysPainter old) => true;
}
