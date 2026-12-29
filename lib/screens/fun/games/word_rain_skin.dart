import 'package:flutter/material.dart';
import '../../../theme/app_theme.dart';
import '../arcade/arcade_game.dart';
import '../arcade/arcade_screen.dart';
import 'word_rain.dart';

/// Word Rain's own look: it is the home page, not one of the hub's games.
class WordRainSkin extends ArcadeSkin {
  const WordRainSkin();

  @override
  Widget menu(ArcadeView view) => _WordRainView(view, _Page.menu);
  @override
  Widget play(ArcadeView view) => _WordRainView(view, _Page.play);
  @override
  Widget results(ArcadeView view) => _WordRainView(view, _Page.results);
}

enum _Page { menu, play, results }

class _WordRainView extends StatelessWidget {
  const _WordRainView(this.view, this.page);
  final ArcadeView view;
  final _Page page;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      final small = box.maxWidth < 560 || box.maxHeight < 520;
      return switch (page) {
        _Page.menu => _buildStartScreen(small),
        _Page.play => _buildGame(box.maxWidth >= 560),
        _Page.results => _buildGameOver(small),
      };
    },
  );

  Widget _buildGame(bool wide) {
    final game = view.game!;
    return Column(
      children: [
        ListenableBuilder(
          listenable: view.changes,
          builder: (_, _) => _buildTopStats(game, wide),
        ),
        Expanded(
          child: Stack(
            fit: StackFit.expand,
            children: [
              view.canvas,
              if (view.paused)
                ColoredBox(
                  color: Colors.white.withValues(alpha: 0.85),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('⏸', style: TextStyle(fontSize: 56)),
                          const SizedBox(height: 12),
                          Text('Game Paused', style: AppTheme.heading(24)),
                          const SizedBox(height: 20),
                          ElevatedButton.icon(
                            icon: const Icon(Icons.play_arrow_rounded),
                            label: const Text('Resume'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 28,
                                vertical: 12,
                              ),
                            ),
                            onPressed: view.togglePause,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        ListenableBuilder(
          listenable: view.changes,
          builder: (_, _) => _buildBottomBar(game.input),
        ),
      ],
    );
  }

  Widget _buildTopStats(ArcadeGame game, bool wide) {
    final gap = wide ? 12.0 : 6.0;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        border: Border(bottom: BorderSide(color: AppTheme.cardBorder)),
      ),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  _StatPill(
                    icon: '⚡',
                    label: 'WPM',
                    value: '${game.time < 2 ? 0 : game.wpm.round()}',
                    color: AppTheme.primary,
                  ),
                  SizedBox(width: gap),
                  _StatPill(
                    icon: '🏆',
                    label: 'Score',
                    value: '${game.score}',
                    color: AppTheme.gold,
                  ),
                  if (wide) ...[
                    SizedBox(width: gap),
                    _StatPill(
                      icon: '📈',
                      label: 'Best',
                      value: '${view.best}',
                      color: AppTheme.success,
                    ),
                  ],
                ],
              ),
            ),
          ),
          Row(
            children: List.generate(
              3,
              (i) => Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Icon(Icons.favorite_rounded,
                  size: 19,
                  color: i < game.lives!
                      ? const Color(0xFFE03131)
                      : AppTheme.cardBorder),
              ),
            ),
          ),
          SizedBox(width: gap),
          _ControlBtn(
            tooltip: view.paused ? 'Resume (Esc)' : 'Pause (Esc)',
            icon: view.paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            color: AppTheme.primary,
            onTap: view.togglePause,
          ),
          const SizedBox(width: 6),
          _ControlBtn(
            tooltip: 'Restart',
            icon: Icons.clear_all_rounded,
            color: AppTheme.textSecondary,
            onTap: view.start,
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(String input) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppTheme.cardBorder)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: input.isNotEmpty
                      ? AppTheme.primary
                      : AppTheme.cardBorder,
                  width: input.isNotEmpty ? 2 : 1,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.keyboard_outlined,
                    color: AppTheme.primary,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: input.isEmpty
                        ? Text(
                            'Just start typing — no clicking needed...',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.body(14, color: AppTheme.textMuted),
                          )
                        : Row(
                            children: [
                              Text(
                                input,
                                style: AppTheme.mono(
                                  17,
                                  color: AppTheme.primary,
                                ).copyWith(fontWeight: FontWeight.bold),
                              ),
                              const _BlinkingCursor(),
                            ],
                          ),
                  ),
                  if (input.isNotEmpty)
                    GestureDetector(
                      onTap: view.release,
                      child: const Icon(
                        Icons.backspace_outlined,
                        color: AppTheme.textMuted,
                        size: 16,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Container(
            decoration: BoxDecoration(
              color: AppTheme.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.cardBorder),
            ),
            child: Row(
              children: [
                _DiffBtn('E', 0, AppTheme.success, view.level, view.setLevel),
                _DiffBtn('M', 1, AppTheme.gold, view.level, view.setLevel),
                _DiffBtn('H', 2, AppTheme.error, view.level, view.setLevel),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStartScreen(bool small) {
    return Container(
      color: AppTheme.background,
      child: Stack(
        children: [
          const _Background(),
          Center(
            child: SingleChildScrollView(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 460),
                margin: EdgeInsets.all(small ? 16 : 32),
                padding: EdgeInsets.all(small ? 20 : 36),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: AppTheme.cardShadow,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('🌧️', style: TextStyle(fontSize: 52)),
                    const SizedBox(height: 12),
                    Text(
                      'Word Rain',
                      style: AppTheme.heading(30, color: AppTheme.textPrimary),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Words fall from above. Type them before they hit the ground. How long can you last?',
                      style: AppTheme.body(14, color: AppTheme.textSecondary),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'DIFFICULTY',
                      style: AppTheme.body(
                        11,
                        color: AppTheme.textMuted,
                      ).copyWith(letterSpacing: 2),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _DiffCard(
                          '😊\nEasy',
                          0,
                          AppTheme.success,
                          view.level,
                          view.setLevel,
                          'Simple words\nSlow speed',
                        ),
                        const SizedBox(width: 8),
                        _DiffCard(
                          '😤\nMedium',
                          1,
                          AppTheme.gold,
                          view.level,
                          view.setLevel,
                          'Mixed words\nMedium speed',
                        ),
                        const SizedBox(width: 8),
                        _DiffCard(
                          '😈\nHard',
                          2,
                          AppTheme.error,
                          view.level,
                          view.setLevel,
                          'Long words\nFast speed',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (view.best > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Text('🏆', style: TextStyle(fontSize: 16)),
                            const SizedBox(width: 6),
                            Text(
                              'Best score: ${view.best}',
                              style: AppTheme.body(
                                14,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.play_arrow_rounded, size: 22),
                        label: Text(
                          'START GAME',
                          style: AppTheme.heading(15, color: Colors.white),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          elevation: 0,
                        ),
                        onPressed: view.start,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGameOver(bool small) {
    final game = view.game!;
    final isNewHigh = view.newBest;
    return Container(
      color: AppTheme.background,
      child: Stack(
        children: [
          const _Background(),
          Center(
            child: SingleChildScrollView(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 420),
                margin: EdgeInsets.all(small ? 16 : 32),
                padding: EdgeInsets.all(small ? 20 : 36),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: AppTheme.cardShadow,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isNewHigh ? '🎉' : '😤',
                      style: const TextStyle(fontSize: 52),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isNewHigh ? 'New High Score!' : 'Game Over',
                      style: AppTheme.heading(
                        26,
                        color: isNewHigh
                            ? AppTheme.success
                            : AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        _ResultBox('SCORE', '${game.score}', AppTheme.primary),
                        const SizedBox(width: 12),
                        _ResultBox(
                          'WPM',
                          '${game.wpm.round()}',
                          AppTheme.success,
                        ),
                        const SizedBox(width: 12),
                        _ResultBox('WORDS', '${game.words}', AppTheme.gold),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _ResultBox(
                          'BEST',
                          '${view.best}',
                          const Color(0xFFB197FC),
                        ),
                        const SizedBox(width: 12),
                        _ResultBox(
                          'DIFFICULTY',
                          const ['EASY', 'MEDIUM', 'HARD'][view.level],
                          AppTheme.textSecondary,
                        ),
                        const SizedBox(width: 12),
                        _ResultBox(
                          'LIVES LEFT',
                          '${game.lives}',
                          AppTheme.error,
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.tune_rounded, size: 16),
                            label: const Text('Change Mode'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.textSecondary,
                              side: const BorderSide(
                                color: AppTheme.cardBorder,
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 13),
                            ),
                            onPressed: view.toMenu,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text('Play Again'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              elevation: 0,
                            ),
                            onPressed: view.start,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Background extends StatefulWidget {
  const _Background();

  @override
  State<_Background> createState() => _BackgroundState();
}

class _BackgroundState extends State<_Background>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 20),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _BackgroundPainter(_ctrl),
      child: const SizedBox.expand(),
    ),
  );
}

class _BackgroundPainter extends CustomPainter {
  _BackgroundPainter(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) =>
      paintRainBackground(canvas, size, t.value * 20);

  @override
  bool shouldRepaint(_BackgroundPainter old) => false;
}

class _StatPill extends StatelessWidget {
  final String icon, label, value;
  final Color color;
  const _StatPill({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: color.withValues(alpha: 0.2)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(icon, style: const TextStyle(fontSize: 13)),
        const SizedBox(width: 5),
        Text(
          '$label ',
          style: AppTheme.body(11, color: AppTheme.textSecondary),
        ),
        Text(
          value,
          style: AppTheme.body(12, color: color, weight: FontWeight.bold),
        ),
      ],
    ),
  );
}

class _ControlBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String tooltip;
  const _ControlBtn({
    required this.tooltip,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.2)),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    ),
  );
}

class _DiffBtn extends StatelessWidget {
  final String label;
  final int mode, current;
  final Color color;
  final void Function(int) onTap;
  const _DiffBtn(this.label, this.mode, this.color, this.current, this.onTap);

  @override
  Widget build(BuildContext context) {
    final active = mode == current;
    return GestureDetector(
      onTap: () => onTap(mode),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: active ? color.withValues(alpha: 0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: AppTheme.body(
            13,
            color: active ? color : AppTheme.textMuted,
            weight: active ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

class _DiffCard extends StatelessWidget {
  final String label, desc;
  final int mode, current;
  final Color color;
  final void Function(int) onTap;
  const _DiffCard(
    this.label,
    this.mode,
    this.color,
    this.current,
    this.onTap,
    this.desc,
  );

  @override
  Widget build(BuildContext context) {
    final active = mode == current;
    return Expanded(
      child: GestureDetector(
        onTap: () => onTap(mode),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            color: active ? color.withValues(alpha: 0.1) : AppTheme.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: active ? color : AppTheme.cardBorder,
              width: active ? 2 : 1,
            ),
          ),
          child: Column(
            children: [
              Text(
                label,
                style: AppTheme.body(
                  13,
                  color: active ? color : AppTheme.textSecondary,
                  weight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                desc,
                style: AppTheme.body(10, color: AppTheme.textMuted),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultBox extends StatelessWidget {
  final String label, value;
  final Color color;
  const _ResultBox(this.label, this.value, this.color);

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Text(value, style: AppTheme.heading(18, color: color)),
          const SizedBox(height: 2),
          Text(
            label,
            style: AppTheme.body(
              9,
              color: AppTheme.textSecondary,
            ).copyWith(letterSpacing: 0.8),
          ),
        ],
      ),
    ),
  );
}

class _BlinkingCursor extends StatefulWidget {
  const _BlinkingCursor();

  @override
  State<_BlinkingCursor> createState() => _BlinkingCursorState();
}

class _BlinkingCursorState extends State<_BlinkingCursor>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 530),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _ctrl,
    builder: (_, _) => Opacity(
      opacity: _ctrl.value > 0.5 ? 1.0 : 0.0,
      child: Container(
        width: 2,
        height: 18,
        margin: const EdgeInsets.only(left: 1),
        decoration: BoxDecoration(
          color: AppTheme.primary,
          borderRadius: BorderRadius.circular(1),
        ),
      ),
    ),
  );
}
