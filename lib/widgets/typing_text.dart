import 'dart:math';
import 'package:flutter/material.dart';
import '../core/typing_engine.dart';
import '../theme/app_theme.dart';

/// Renders a [TypingEngine]'s text with a gliding caret.
///
/// Only the visible lines are laid out and only the line being typed changes
/// per keystroke, so long texts cost the same as short ones.
class TypingText extends StatefulWidget {
  const TypingText({
    super.key,
    required this.engine,
    required this.fontSize,
    this.maxLines = 4,
  });

  final TypingEngine engine;
  final double fontSize;
  final int maxLines;

  @override
  State<TypingText> createState() => _TypingTextState();
}

class _Line {
  final int first, last; // word indexes, inclusive
  const _Line(this.first, this.last);
}

class _TypingTextState extends State<TypingText>
    with SingleTickerProviderStateMixin {
  static const _lineSpacing = 1.65;

  late final _ctrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 90), value: 1);
  final Map<int, (String, TextPainter)> _cache = {};
  List<_Line> _lines = const [];
  double _charWidth = 0, _width = 0;

  Offset _caretFrom = Offset.zero, _caretTo = Offset.zero;
  double _scrollFrom = 0, _scrollTo = 0;
  double get _t => Curves.easeOut.transform(_ctrl.value);
  Offset get _caret => Offset.lerp(_caretFrom, _caretTo, _t)!;
  double get _scroll => _scrollFrom + (_scrollTo - _scrollFrom) * _t;
  double get _lineHeight => widget.fontSize * _lineSpacing;

  TextStyle get _base => AppTheme.mono(widget.fontSize).copyWith(height: 1.3);

  @override
  void initState() {
    super.initState();
    widget.engine.addListener(_onEngine);
    PaintingBinding.instance.systemFonts.addListener(_onFonts);
  }

  @override
  void didUpdateWidget(TypingText old) {
    super.didUpdateWidget(old);
    if (old.engine != widget.engine) {
      old.engine.removeListener(_onEngine);
      widget.engine.addListener(_onEngine);
      _reset();
    } else if (old.fontSize != widget.fontSize ||
        old.maxLines != widget.maxLines) {
      _reset();
    }
  }

  @override
  void dispose() {
    widget.engine.removeListener(_onEngine);
    PaintingBinding.instance.systemFonts.removeListener(_onFonts);
    _clearCache();
    _ctrl.dispose();
    super.dispose();
  }

  void _onFonts() {
    if (mounted) setState(_reset);
  }

  void _clearCache() {
    for (final e in _cache.values) {
      e.$2.dispose();
    }
    _cache.clear();
  }

  void _reset() {
    _clearCache();
    _charWidth = 0;
    _width = 0;
  }

  void _measure() {
    final tp = TextPainter(
        text: TextSpan(text: '0' * 20, style: _base),
        textDirection: TextDirection.ltr)
      ..layout();
    _charWidth = tp.width / 20;
    tp.dispose();
  }

  int _shownLength(int word) {
    final e = widget.engine;
    final want = e.words[word].length;
    return word < e.typed.length ? max(want, e.typed[word].length) : want;
  }

  void _wrap() {
    final perLine = max(4, (_width / _charWidth).floor());
    final e = widget.engine;
    final lines = <_Line>[];
    var first = 0, used = 0;
    for (var i = 0; i < e.words.length; i++) {
      final len = _shownLength(i);
      if (i > first && used + 1 + len > perLine) {
        lines.add(_Line(first, i - 1));
        first = i;
        used = 0;
      }
      used += len + (i > first ? 1 : 0);
      if (e.breaksAfter.contains(i) && i < e.words.length - 1) {
        lines.add(_Line(first, i));
        first = i + 1;
        used = 0;
      }
    }
    if (first < e.words.length) lines.add(_Line(first, e.words.length - 1));
    _lines = lines;
  }

  int get _currentLine {
    final w = widget.engine.wordIndex;
    return max(0, _lines.indexWhere((l) => w >= l.first && w <= l.last));
  }

  void _target({bool jump = false}) {
    final e = widget.engine;
    final line = _currentLine;
    var col = 0;
    for (var i = _lines[line].first; i < e.wordIndex; i++) {
      col += _shownLength(i) + 1;
    }
    col += e.currentTyped.length;
    // Keep one finished line in view above the current one.
    final top = min(max(0, line - 1), max(0, _lines.length - widget.maxLines));
    final caret = Offset(col * _charWidth, line * _lineHeight);
    final scroll = top * _lineHeight;
    if (jump) {
      _caretFrom = _caretTo = caret;
      _scrollFrom = _scrollTo = scroll;
      _ctrl.value = 1;
    } else if (caret != _caretTo || scroll != _scrollTo) {
      _caretFrom = _caret;
      _scrollFrom = _scroll;
      _caretTo = caret;
      _scrollTo = scroll;
      _ctrl.forward(from: 0);
    }
  }

  void _onEngine() {
    if (_charWidth == 0 || !mounted) return;
    final before = _lines.length;
    _wrap();
    _target();
    if (_lines.length != before) {
      setState(() {}); // the box may need to grow
    } else {
      _repaint.value++;
    }
  }

  final _repaint = ValueNotifier(0);

  TextPainter _paintLine(int index) {
    final e = widget.engine;
    final line = _lines[index];
    final key = StringBuffer('${line.first}:${line.last}:');
    for (var i = line.first; i <= line.last && i < e.typed.length; i++) {
      key
        ..write(e.typed[i])
        ..write(' ');
    }
    final stopped = e.stopOnError && e.lastWasWrong;
    final current = e.wordIndex >= line.first && e.wordIndex <= line.last;
    if (current) key.write('|${e.wordIndex}$stopped');
    final signature = key.toString();
    final hit = _cache[index];
    if (hit != null && hit.$1 == signature) return hit.$2;
    hit?.$2.dispose();

    final spans = <TextSpan>[];
    final run = StringBuffer();
    TextStyle? style;
    void flush() {
      if (run.isNotEmpty) spans.add(TextSpan(text: run.toString(), style: style));
      run.clear();
    }

    void put(String c, TextStyle s) {
      if (!identical(s, style)) {
        flush();
        style = s;
      }
      run.write(c);
    }

    const underline = TextDecoration.underline;
    const untyped = TextStyle(color: Color(0xFF9AA4C2));
    const right = TextStyle(color: AppTheme.textPrimary);
    const wrong = TextStyle(color: Color(0xFFE03131));
    const extra = TextStyle(color: Color(0xFFB02525));
    TextStyle under(TextStyle s) => s.copyWith(
        decoration: underline, decorationColor: const Color(0xFFE03131));
    final marked = {
      for (final s in [untyped, right, wrong, extra]) s: under(s)
    };
    const blocked = TextStyle(
        color: Color(0xFFE03131), backgroundColor: Color(0x33E03131));

    for (var i = line.first; i <= line.last; i++) {
      final want = e.words[i];
      final got = i < e.typed.length ? e.typed[i] : '';
      final failed = i < e.wordIndex && got != want;
      for (var c = 0; c < max(want.length, got.length); c++) {
        final s = c >= want.length
            ? extra
            : c >= got.length
                ? untyped
                : got[c] == want[c]
                    ? right
                    : wrong;
        final isBlocked = stopped && i == e.wordIndex && c == got.length;
        put(c < want.length ? want[c] : got[c],
            isBlocked ? blocked : (failed ? marked[s]! : s));
      }
      if (i < line.last || i == e.wordIndex) {
        final isBlocked =
            stopped && i == e.wordIndex && got.length >= want.length;
        put(' ', isBlocked ? blocked : untyped);
      }
    }
    flush();
    final tp = TextPainter(
      text: TextSpan(style: _base, children: spans),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    _cache[index] = (signature, tp);
    return tp;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        if (_charWidth == 0 || box.maxWidth != _width) {
          _clearCache();
          _measure();
          _width = box.maxWidth;
          _wrap();
          _target(jump: true);
        }
        final rows = min(widget.maxLines, _lines.length);
        return Semantics(
          label: widget.engine.words.join(' '),
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size(box.maxWidth, rows * _lineHeight),
              painter: _TextPainter(this),
            ),
          ),
        );
      });
}

class _TextPainter extends CustomPainter {
  _TextPainter(this.s) : super(repaint: Listenable.merge([s._ctrl, s._repaint]));
  final _TypingTextState s;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(-4, 0, size.width + 4, size.height));
    canvas.translate(0, -s._scroll);
    final h = s._lineHeight;
    final from = max(0, (s._scroll / h).floor());
    final to = min(s._lines.length - 1, ((s._scroll + size.height) / h).ceil());
    for (var i = from; i <= to; i++) {
      final tp = s._paintLine(i);
      tp.paint(canvas, Offset(0, i * h + (h - tp.height) / 2));
    }
    if (!s.widget.engine.finished) {
      final c = s._caret;
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(c.dx - 1.5, c.dy + h * .14, 3, h * .72),
              const Radius.circular(2)),
          Paint()..color = AppTheme.primary);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TextPainter old) => true;
}
