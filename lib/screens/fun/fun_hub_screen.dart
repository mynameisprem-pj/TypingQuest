import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_scaffold.dart';
import 'arcade/arcade_screen.dart';
import 'arcade/catalog.dart';

class FunHubScreen extends StatefulWidget {
  const FunHubScreen({super.key});

  @override
  State<FunHubScreen> createState() => _FunHubScreenState();
}

class _FunHubScreenState extends State<FunHubScreen> {
  List<int> _best = List.filled(arcadeGames.length, 0);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final best = <int>[];
    for (final game in arcadeGames) {
      var top = 0;
      for (var level = 0; level < 3; level++) {
        final score = await game.bestScore(level);
        if (score > top) top = score;
      }
      best.add(top);
    }
    if (mounted) setState(() => _best = best);
  }

  Future<void> _open(ArcadeSpec game) async {
    await Navigator.push(
        context, MaterialPageRoute(builder: (_) => ArcadeScreen(game)));
    _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppTheme.background,
        appBar: const PageBar('Games'),
        body: LayoutBuilder(builder: (_, box) {
          final columns = box.maxWidth > 980
              ? 4
              : box.maxWidth > 680
                  ? 3
                  : box.maxWidth > 460
                      ? 2
                      : 1;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(children: [
                  for (var i = 0; i < arcadeGames.length; i += columns)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var j = i; j < i + columns; j++) ...[
                              if (j > i) const SizedBox(width: 12),
                              Expanded(
                                child: j < arcadeGames.length
                                    ? _card(j, wide: columns == 1)
                                    : const SizedBox(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          );
        }),
      );

  Widget _card(int i, {required bool wide}) {
    final game = arcadeGames[i];
    final icon = Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: const Color(0xFF0E1424),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(game.icon, color: game.accent, size: 26),
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(game.title, style: AppTheme.heading(16, weight: FontWeight.w600)),
        const SizedBox(height: 3),
        Text(game.tagline,
            style: AppTheme.body(13, color: AppTheme.textSecondary)
                .copyWith(height: 1.4)),
        if (_best[i] > 0) ...[
          const SizedBox(height: 6),
          Text('Best ${_best[i]}',
              style: AppTheme.body(12,
                  color: AppTheme.textPrimary, weight: FontWeight.w600)),
        ],
      ],
    );
    return TapCard(
      onTap: () => _open(game),
      padding: const EdgeInsets.all(16),
      child: wide
          ? Row(children: [
              icon,
              const SizedBox(width: 14),
              Expanded(child: text),
              const Icon(Icons.chevron_right_rounded,
                  color: AppTheme.textSecondary),
            ])
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [icon, const SizedBox(height: 14), text]),
    );
  }
}
