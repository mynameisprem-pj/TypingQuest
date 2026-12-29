import 'dart:math';
import 'package:flutter/material.dart';
import '../core/typing_engine.dart';
import '../theme/app_theme.dart';

class ResultAction {
  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool primary;

  /// Keyboard shortcut shown on the button, e.g. "Tab".
  final String? shortcut;
  const ResultAction(this.label, this.icon, this.onPressed,
      {this.primary = false, this.shortcut});
}

/// Pass/fail line above the numbers.
class ResultVerdict {
  final String text;
  final bool passed;
  const ResultVerdict(this.text, {required this.passed});
}

/// Full-page results: headline speed and accuracy, speed over time, and the
/// character breakdown.
class ResultDashboard extends StatelessWidget {
  const ResultDashboard({
    super.key,
    required this.result,
    required this.testType,
    required this.actions,
    this.verdict,
    this.stars,
    this.personalBest = false,
    this.previousBest,
  });

  final TypingResult result;

  /// Short description, e.g. "time 60" or "beginner, level 4".
  final String testType;
  final List<ResultAction> actions;
  final ResultVerdict? verdict;
  final int? stars;
  final bool personalBest;
  final int? previousBest;

  @override
  Widget build(BuildContext context) {
    final r = result;
    return LayoutBuilder(builder: (context, box) {
      final wide = box.maxWidth >= 720;
      final headline = [
        BigStat(
          label: 'wpm',
          value: '${r.wpm.round()}',
          hint: r.wpm.toStringAsFixed(2),
          badge: personalBest ? 'Personal best' : null,
        ),
        BigStat(
          label: 'accuracy',
          value: '${r.accuracy.floor()}%',
          hint: '${r.accuracy.toStringAsFixed(2)}%',
        ),
      ];
      final chart = ResultChart(result: r, height: wide ? 220 : 180);

      final keys = r.missedKeys.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      return SingleChildScrollView(
        padding: EdgeInsets.symmetric(
            horizontal: wide ? 40 : 18, vertical: wide ? 32 : 18),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (verdict != null) ...[
                  _VerdictLine(verdict: verdict!, stars: stars),
                  const SizedBox(height: 18),
                ],
                if (wide)
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                      width: 170,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          headline[0],
                          const SizedBox(height: 14),
                          headline[1],
                        ],
                      ),
                    ),
                    Expanded(child: chart),
                  ])
                else ...[
                  Row(children: [
                    for (final h in headline) Expanded(child: h),
                  ]),
                  const SizedBox(height: 14),
                  chart,
                ],
                SizedBox(height: wide ? 28 : 20),
                StatGrid(stats: [
                  ('test type', testType, null),
                  ('raw', '${r.raw.round()}', 'Every keystroke, right or wrong'),
                  (
                    'characters',
                    '${r.correctChars}/${r.incorrectChars}/${r.extraChars}/${r.missedChars}',
                    'Correct / incorrect / extra / missed'
                  ),
                  (
                    'consistency',
                    '${r.consistency.round()}%',
                    'How steady your speed was'
                  ),
                  ('time', _time(r.seconds), null),
                  if (previousBest != null && previousBest! > 0)
                    ('best', '$previousBest wpm', null),
                ]),
                const SizedBox(height: 10),
                Text(
                  'Characters: correct / incorrect / extra / missed',
                  style: AppTheme.body(12, color: AppTheme.textSecondary),
                ),
                if (keys.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  _KeysToPractise(keys: keys.take(6).toList()),
                ],
                const SizedBox(height: 28),
                ResultActions(actions: actions),
              ],
            ),
          ),
        ),
      );
    });
  }

  static String _time(double s) {
    if (s < 60) return '${s.toStringAsFixed(s == s.roundToDouble() ? 0 : 1)}s';
    final whole = s.round();
    return '${whole ~/ 60}m ${whole % 60}s';
  }
}

class _VerdictLine extends StatelessWidget {
  const _VerdictLine({required this.verdict, this.stars});
  final ResultVerdict verdict;
  final int? stars;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 12,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(
              verdict.passed
                  ? Icons.check_circle_rounded
                  : Icons.error_outline_rounded,
              size: 22,
              color: verdict.passed ? AppTheme.success : AppTheme.error),
          Text(verdict.text, style: AppTheme.heading(17)),
          if (stars != null)
            Semantics(
              label: '$stars of 3 stars',
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                for (var i = 0; i < 3; i++)
                  Icon(i < stars! ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: 22,
                      color: i < stars! ? AppTheme.gold : AppTheme.textMuted),
              ]),
            ),
        ],
      );
}

/// A headline number with its label above.
class BigStat extends StatelessWidget {
  const BigStat({
    super.key,
    required this.label,
    required this.value,
    this.hint,
    this.badge,
  });
  final String label, value;
  final String? hint, badge;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppTheme.body(16, color: AppTheme.textSecondary)),
          Tooltip(
            message: hint ?? '',
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: AppTheme.mono(54, color: AppTheme.primary)
                      .copyWith(fontWeight: FontWeight.w500, height: 1.1)),
            ),
          ),
          if (badge != null)
            Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.workspace_premium_rounded,
                  size: 15, color: AppTheme.gold),
              const SizedBox(width: 4),
              Text(badge!,
                  style: AppTheme.body(12,
                      color: AppTheme.textPrimary, weight: FontWeight.w600)),
            ]),
        ],
      );
}

/// Labelled values that wrap to as many columns as fit.
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.stats});

  /// (label, value, tooltip)
  final List<(String, String, String?)> stats;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final columns = max(1, min(stats.length, (box.maxWidth / 140).floor()));
        final width = (box.maxWidth - 16 * (columns - 1)) / columns;
        return Wrap(spacing: 16, runSpacing: 16, children: [
          for (final (label, value, tip) in stats)
            SizedBox(
              width: width.floorToDouble(),
              child: Tooltip(
                message: tip ?? '',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: AppTheme.body(13, color: AppTheme.textSecondary)),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(value,
                          style: AppTheme.mono(22, color: AppTheme.textPrimary)
                              .copyWith(fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
              ),
            ),
        ]);
      });
}

class _KeysToPractise extends StatelessWidget {
  const _KeysToPractise({required this.keys});
  final List<MapEntry<String, int>> keys;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('Keys to practise',
              style: AppTheme.body(13, color: AppTheme.textSecondary)),
          for (final k in keys)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppTheme.surface,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppTheme.cardBorder),
              ),
              child: Text.rich(TextSpan(children: [
                TextSpan(
                    text: k.key == ' ' ? 'space' : k.key,
                    style: AppTheme.mono(15)
                        .copyWith(fontWeight: FontWeight.w600)),
                TextSpan(
                    text: '  ${k.value} missed',
                    style: AppTheme.body(12, color: AppTheme.textSecondary)),
              ])),
            ),
        ],
      );
}

class ResultActions extends StatelessWidget {
  const ResultActions({super.key, required this.actions});
  final List<ResultAction> actions;

  @override
  Widget build(BuildContext context) => Wrap(
        alignment: WrapAlignment.center,
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final a in actions)
            a.primary
                ? FilledButton.icon(
                    onPressed: a.onPressed,
                    icon: Icon(a.icon, size: 18),
                    label: _label(a),
                    style: _style,
                  )
                : OutlinedButton.icon(
                    onPressed: a.onPressed,
                    icon: Icon(a.icon, size: 18),
                    label: _label(a),
                    style: _style,
                  ),
        ],
      );

  static final _style = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(0, 46)),
    padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 18)),
    shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
    side: const WidgetStatePropertyAll(BorderSide(color: AppTheme.cardBorder)),
  );

  Widget _label(ResultAction a) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text(a.label),
        if (a.shortcut != null && !_touch) ...[
          const SizedBox(width: 8),
          Opacity(
              opacity: .65,
              child: Text(a.shortcut!, style: const TextStyle(fontSize: 11))),
        ],
      ]);

  static bool get _touch {
    final p = WidgetsBinding.instance.platformDispatcher.views.first;
    return p.physicalSize.width / p.devicePixelRatio < 600;
  }
}

/// WPM and raw speed over time with mistakes marked, on one shared scale.
class ResultChart extends StatefulWidget {
  const ResultChart({super.key, required this.result, this.height = 220});
  final TypingResult result;
  final double height;

  static const wpmColor = Color(0xFF4C6EF5);
  static const rawColor = Color(0xFF0CA678);
  static const errorColor = Color(0xFFE03131);

  @override
  State<ResultChart> createState() => _ResultChartState();
}

class _ResultChartState extends State<ResultChart> {
  int? _hover;

  @override
  Widget build(BuildContext context) {
    final samples = widget.result.samples;
    if (samples.length < 2) {
      return SizedBox(
        height: 72,
        child: Center(
          child: Text('Too short to chart. Type for a few seconds next time.',
              textAlign: TextAlign.center,
              style: AppTheme.body(13, color: AppTheme.textSecondary)),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Wrap(alignment: WrapAlignment.end, spacing: 16, runSpacing: 4, children: [
        _legend('wpm', ResultChart.wpmColor),
        _legend('raw', ResultChart.rawColor, thin: true),
        if (samples.any((s) => s.errors > 0)) _legend('errors', null),
      ]),
      const SizedBox(height: 8),
      SizedBox(
        height: widget.height,
        child: LayoutBuilder(builder: (context, box) {
          final size = Size(box.maxWidth, widget.height);
          final geo = _Geometry(samples, size);
          void at(Offset p) {
            var best = 0;
            for (var i = 1; i < samples.length; i++) {
              if ((geo.x(samples[i].second) - p.dx).abs() <
                  (geo.x(samples[best].second) - p.dx).abs()) {
                best = i;
              }
            }
            if (best != _hover) setState(() => _hover = best);
          }

          final hover = _hover;
          return MouseRegion(
            onHover: (e) => at(e.localPosition),
            onExit: (_) => setState(() => _hover = null),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => at(d.localPosition),
              onHorizontalDragUpdate: (d) => at(d.localPosition),
              child: Stack(clipBehavior: Clip.none, children: [
                CustomPaint(size: size, painter: _ChartPainter(geo, hover)),
                if (hover != null)
                  Positioned(
                    left: (geo.x(samples[hover].second) + 10 > size.width - 120)
                        ? null
                        : geo.x(samples[hover].second) + 10,
                    right: (geo.x(samples[hover].second) + 10 > size.width - 120)
                        ? size.width - geo.x(samples[hover].second) + 10
                        : null,
                    top: 4,
                    child: IgnorePointer(child: _tooltip(samples[hover])),
                  ),
              ]),
            ),
          );
        }),
      ),
    ]);
  }

  Widget _legend(String text, Color? color, {bool thin = false}) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        if (color == null)
          const Icon(Icons.close_rounded,
              size: 14, color: ResultChart.errorColor)
        else
          Container(width: 16, height: thin ? 1.5 : 3, color: color),
        const SizedBox(width: 6),
        Text(text, style: AppTheme.body(12, color: AppTheme.textSecondary)),
      ]);

  Widget _tooltip(ResultSample s) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.cardBorder),
          boxShadow: AppTheme.softShadow,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${s.second.toStringAsFixed(s.second % 1 == 0 ? 0 : 1)} s',
              style: AppTheme.body(11, color: AppTheme.textSecondary)),
          Text('wpm ${s.wpm.round()}',
              style: AppTheme.body(12, weight: FontWeight.w600)),
          Text('raw ${s.raw.round()}', style: AppTheme.body(12)),
          Text('errors ${s.errors}', style: AppTheme.body(12)),
        ]),
      );
}

class _Geometry {
  _Geometry(this.samples, this.size) {
    final peak = samples.fold(0.0, (m, s) => max(m, max(s.wpm, s.raw)));
    step = [10, 20, 25, 50, 100, 200, 500]
        .firstWhere((s) => peak / s <= 4, orElse: () => 1000)
        .toDouble();
    top = max(step, (peak / step).ceil() * step);
  }
  final List<ResultSample> samples;
  final Size size;
  late final double step, top;

  static const left = 34.0, bottom = 22.0, pad = 8.0;
  double get plotBottom => size.height - bottom;
  double get _start => samples.first.second;
  double x(double second) =>
      left +
      pad +
      (second - _start) /
          max(.001, samples.last.second - _start) *
          (size.width - left - pad * 2);
  double y(double wpm) => plotBottom - wpm / top * (plotBottom - pad);
}

class _ChartPainter extends CustomPainter {
  _ChartPainter(this.g, this.hover);
  final _Geometry g;
  final int? hover;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = AppTheme.cardBorder
      ..strokeWidth = 1;
    for (var v = 0.0; v <= g.top; v += g.step) {
      final y = g.y(v);
      canvas.drawLine(Offset(_Geometry.left, y), Offset(size.width, y), grid);
      _label(canvas, '${v.round()}', Offset(_Geometry.left - 6, y), right: true);
    }
    final span = g.samples.last.second;
    final maxLabels = max(2, size.width ~/ 70);
    final every = [1, 2, 5, 10, 15, 30, 60, 120, 300]
        .firstWhere((s) => span / s <= maxLabels, orElse: () => 600);
    for (var s = every; s <= span; s += every) {
      if (s < g.samples.first.second) continue;
      _label(canvas, '${s}s', Offset(g.x(s.toDouble()), size.height - 8));
    }

    _line(canvas, [for (final s in g.samples) Offset(g.x(s.second), g.y(s.raw))],
        ResultChart.rawColor.withValues(alpha: .65), 1.5);
    _line(canvas, [for (final s in g.samples) Offset(g.x(s.second), g.y(s.wpm))],
        ResultChart.wpmColor, 2.5);

    for (final s in g.samples) {
      if (s.errors == 0) continue;
      final c = Offset(g.x(s.second), g.y(s.raw));
      final cross = Path()
        ..moveTo(c.dx - 4, c.dy - 4)
        ..lineTo(c.dx + 4, c.dy + 4)
        ..moveTo(c.dx + 4, c.dy - 4)
        ..lineTo(c.dx - 4, c.dy + 4);
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(cross, p..color = AppTheme.background..strokeWidth = 5);
      canvas.drawPath(
          cross, p..color = ResultChart.errorColor..strokeWidth = 2);
    }

    if (hover != null && hover! < g.samples.length) {
      final s = g.samples[hover!];
      final x = g.x(s.second);
      canvas.drawLine(Offset(x, _Geometry.pad), Offset(x, g.plotBottom),
          Paint()..color = AppTheme.textMuted);
      for (final (v, c) in [
        (s.raw, ResultChart.rawColor),
        (s.wpm, ResultChart.wpmColor)
      ]) {
        canvas.drawCircle(Offset(x, g.y(v)), 6, Paint()..color = Colors.white);
        canvas.drawCircle(Offset(x, g.y(v)), 4, Paint()..color = c);
      }
    }
  }

  /// Monotone cubic, so the curve never overshoots the data.
  void _line(Canvas canvas, List<Offset> p, Color color, double width) {
    final n = p.length;
    final slope = [
      for (var i = 0; i < n - 1; i++)
        (p[i + 1].dy - p[i].dy) / max(.001, p[i + 1].dx - p[i].dx)
    ];
    final m = [
      for (var i = 0; i < n; i++)
        i == 0
            ? slope.first
            : i == n - 1
                ? slope.last
                : slope[i - 1] * slope[i] <= 0
                    ? 0.0
                    : 2 * slope[i - 1] * slope[i] / (slope[i - 1] + slope[i])
    ];
    final path = Path()..moveTo(p[0].dx, p[0].dy);
    for (var i = 0; i < n - 1; i++) {
      final dx = (p[i + 1].dx - p[i].dx) / 3;
      path.cubicTo(p[i].dx + dx, p[i].dy + m[i] * dx, p[i + 1].dx - dx,
          p[i + 1].dy - m[i + 1] * dx, p[i + 1].dx, p[i + 1].dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round
          ..strokeWidth = width);
  }

  void _label(Canvas canvas, String s, Offset at, {bool right = false}) {
    final tp = TextPainter(
        text: TextSpan(
            text: s, style: AppTheme.body(11, color: AppTheme.textSecondary)),
        textDirection: TextDirection.ltr)
      ..layout();
    tp.paint(canvas,
        Offset(right ? at.dx - tp.width : at.dx - tp.width / 2, at.dy - tp.height / 2));
    tp.dispose();
  }

  @override
  bool shouldRepaint(_ChartPainter old) => old.hover != hover || old.g != g;
}
