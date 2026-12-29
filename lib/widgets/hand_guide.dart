import 'package:flutter/material.dart';
import '../core/keyboard_layout.dart';
import '../theme/app_theme.dart';

/// Where each fingertip currently is, in the painter's coordinates.
typedef FingerTips = Map<Finger, Offset>;

const _homeKeys = {
  Finger.leftPinky: 'a',
  Finger.leftRing: 's',
  Finger.leftMiddle: 'd',
  Finger.leftIndex: 'f',
  Finger.rightIndex: 'j',
  Finger.rightMiddle: 'k',
  Finger.rightRing: 'l',
  Finger.rightPinky: ';',
};

/// Resting position on the home row. [centerOf] maps a key to its centre.
FingerTips homeTips(Offset Function(String key) centerOf) {
  final space = centerOf(' ');
  final g = centerOf('g'), h = centerOf('h');
  return {
    for (final e in _homeKeys.entries) e.key: centerOf(e.value),
    Finger.leftThumb: Offset(g.dx + (h.dx - g.dx) * .1, space.dy),
    Finger.rightThumb: Offset(g.dx + (h.dx - g.dx) * .9, space.dy),
  };
}

/// Draws two translucent hands over a keyboard, with the fingers that must
/// press the next key coloured.
class HandsPainter extends CustomPainter {
  HandsPainter({
    required this.home,
    required this.from,
    required this.to,
    required this.active,
    required this.unit,
    required this.animation,
    this.dark = false,
  }) : super(repaint: animation);

  final FingerTips home, from, to;
  final Set<Finger> active;

  /// Size of a letter key.
  final Size unit;
  final Animation<double> animation;
  final bool dark;

  static const _left = [
    Finger.leftPinky,
    Finger.leftRing,
    Finger.leftMiddle,
    Finger.leftIndex,
    Finger.leftThumb,
  ];
  static const _right = [
    Finger.rightPinky,
    Finger.rightRing,
    Finger.rightMiddle,
    Finger.rightIndex,
    Finger.rightThumb,
  ];

  // Knuckle drop below the resting fingertip, in key heights.
  static const _drop = [1.75, 1.7, 1.65, 1.75, .85];
  static const _thickness = [.52, .58, .6, .6, .64];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final t = Curves.easeOutCubic.transform(animation.value);
    final tips = {
      for (final f in to.keys) f: Offset.lerp(from[f] ?? to[f], to[f], t)!,
    };
    _hand(canvas, size, _left, tips);
    _hand(canvas, size, _right, tips);
  }

  void _hand(Canvas canvas, Size size, List<Finger> fingers, FingerTips tips) {
    final uw = unit.width, uh = unit.height;
    final sign = fingers.first.isLeft ? 1.0 : -1.0;
    final centerX = (home[fingers[0]]!.dx + home[fingers[3]]!.dx) / 2 +
        sign * uw * .25;
    final homeY = home[fingers[0]]!.dy;

    final bases = <Offset>[];
    for (var i = 0; i < 5; i++) {
      final rest = home[fingers[i]]!;
      final reach = tips[fingers[i]]! - rest;
      final base = i == 4
          ? Offset(centerX + sign * uw * 1.0, homeY + uh * 2.95)
          : Offset(rest.dx + (centerX - rest.dx) * .22,
              homeY + uh * _drop[i]);
      bases.add(base + reach * (i == 4 ? .1 : .28));
    }

    final palm = Path()
      ..moveTo(bases[0].dx - sign * uw * .3, bases[0].dy)
      ..lineTo(bases[1].dx, bases[1].dy - uh * .05)
      ..lineTo(bases[2].dx, bases[2].dy - uh * .05)
      ..lineTo(bases[3].dx + sign * uw * .3, bases[3].dy)
      ..quadraticBezierTo(centerX + sign * uw * 1.9, homeY + uh * 2.7,
          centerX + sign * uw * 1.25, homeY + uh * 3.4)
      ..lineTo(centerX + sign * uw * .95, homeY + uh * 5)
      ..lineTo(centerX - sign * uw * .95, homeY + uh * 5)
      ..quadraticBezierTo(centerX - sign * uw * 1.7, homeY + uh * 3,
          bases[0].dx - sign * uw * .3, bases[0].dy)
      ..close();

    // The whole hand is drawn opaque into one layer and faded together, so
    // overlapping fingers and palm read as a single shape.
    final skin = dark ? const Color(0xFFB9C2DD) : const Color(0xFF8D99BC);
    final edge = dark ? const Color(0xFFFFFFFF) : const Color(0xFF3D4A73);
    canvas.saveLayer(
        Offset.zero & size, Paint()..color = const Color(0x52000000));
    for (final outline in [true, false]) {
      final grow = outline ? 2.5 : 0.0;
      final paint = Paint()
        ..color = outline ? edge : skin
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (var i = 0; i < 5; i++) {
        canvas.drawPath(
            _finger(bases[i], tips[fingers[i]]!, sign, i),
            paint
              ..style = PaintingStyle.stroke
              ..strokeWidth = uw * _thickness[i] + grow);
      }
      canvas.drawPath(palm, paint..style = PaintingStyle.fill);
      canvas.drawPath(
          palm,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = uw * .3 + grow);
    }
    canvas.restore();

    for (var i = 0; i < 5; i++) {
      final f = fingers[i];
      if (!active.contains(f)) continue;
      final tip = tips[f]!;
      canvas.saveLayer(
          Offset.zero & size, Paint()..color = const Color(0x8C000000));
      canvas.drawPath(
          _finger(bases[i], tip, sign, i),
          Paint()
            ..color = f.color
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = uw * _thickness[i]);
      canvas.restore();
      canvas.drawCircle(
          tip,
          uw * .4,
          Paint()
            ..color = dark ? Colors.white : AppTheme.textPrimary
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
  }

  Path _finger(Offset base, Offset tip, double sign, int i) {
    final mid = Offset.lerp(base, tip, .5)!;
    // A slight outward bend keeps the fingers from looking like sticks.
    final bend = (i == 4 ? .25 : .06 * (2 - i)) * unit.width * -sign;
    return Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo(mid.dx + bend, mid.dy, tip.dx, tip.dy);
  }

  @override
  bool shouldRepaint(HandsPainter old) => true;
}

/// Moves the hands smoothly from one key to the next.
class HandsOverlay extends StatefulWidget {
  const HandsOverlay({
    super.key,
    required this.home,
    required this.unit,
    required this.targets,
    this.dark = false,
  });

  final FingerTips home;
  final Size unit;

  /// Fingers that must move, and where to.
  final FingerTips targets;
  final bool dark;

  @override
  State<HandsOverlay> createState() => _HandsOverlayState();
}

class _HandsOverlayState extends State<HandsOverlay>
    with SingleTickerProviderStateMixin {
  late final _ctrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 110), value: 1);
  late FingerTips _from = _to;
  FingerTips get _to => {...widget.home, ...widget.targets};

  @override
  void didUpdateWidget(HandsOverlay old) {
    super.didUpdateWidget(old);
    if (old.unit != widget.unit) {
      _from = _to;
      _ctrl.value = 1;
      return;
    }
    final before = {...old.home, ...old.targets};
    final t = Curves.easeOutCubic.transform(_ctrl.value);
    _from = {
      for (final f in before.keys)
        f: Offset.lerp(_from[f] ?? before[f], before[f], t)!,
    };
    _ctrl.forward(from: 0);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.infinite,
            painter: HandsPainter(
              home: widget.home,
              from: _from,
              to: _to,
              active: widget.targets.keys.toSet(),
              unit: widget.unit,
              animation: _ctrl,
              dark: widget.dark,
            ),
          ),
        ),
      );
}

/// "Left index finger" + key name, with the finger's colour as a swatch.
class FingerInstruction extends StatelessWidget {
  const FingerInstruction({super.key, required this.char});
  final String? char;

  @override
  Widget build(BuildContext context) {
    final stroke = UsKeyboard.strokeFor(char);
    final finger = stroke?.key.finger;
    final key = char == ' ' ? 'Space' : char ?? '';
    final text = stroke == null
        ? 'Rest your fingers on A S D F and J K L ;'
        : '${finger!.label}  ·  $key'
            '${stroke.shift ? '  ·  hold ${finger.isLeft ? 'right' : 'left'} Shift' : ''}';
    return SizedBox(
      height: 24,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: finger?.color ?? AppTheme.cardBorder,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(text,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.body(13,
                    color: AppTheme.textPrimary, weight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}
