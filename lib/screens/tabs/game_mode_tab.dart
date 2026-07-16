import 'package:flutter/material.dart';

import '../../core/game_assets.dart';
import '../../core/storage.dart';
import '../../core/theme.dart';
import '../../game/level.dart';
import '../../widgets/app_background.dart';
import '../../widgets/game_button.dart';
import '../game_screen.dart';
import '../level_select_screen.dart';
import '../root_tab_scaffold.dart';

/// The "Game Mode" tab: pick how you want to play.
class GameModeTab extends StatefulWidget {
  const GameModeTab({super.key, required this.onSelectTab});

  final ValueChanged<AppTab> onSelectTab;

  @override
  State<GameModeTab> createState() => _GameModeTabState();
}

class _GameModeTabState extends State<GameModeTab> {
  void _refreshOnReturn(Future<void> route) {
    route.then((_) {
      if (mounted) setState(() {});
    });
  }

  void _playNextLevel() {
    final id = Storage.instance.nextLevelId(kCampaign.length);
    _refreshOnReturn(
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => GameScreen(mode: GameMode.campaign, levelId: id),
      )),
    );
  }

  void _openLevels() {
    _refreshOnReturn(
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => const LevelSelectScreen(),
      )),
    );
  }

  void _startChaos(ChaosDifficulty difficulty) {
    Navigator.of(context).pop(); // close chooser
    _refreshOnReturn(
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) =>
            GameScreen(mode: GameMode.chaos, chaosDifficulty: difficulty),
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storage = Storage.instance;
    final nextId = storage.nextLevelId(kCampaign.length);
    final nextLevel = kCampaign[nextId];
    final completed = storage.levelsCompleted(kCampaign.length);
    final allDone = completed >= kCampaign.length;

    return AppBackground(
      asset: AssetPaths.bgGame,
      scrim: 0.32,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final contentW =
                constraints.maxWidth < 440 ? constraints.maxWidth : 440.0;
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: contentW),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      OutlinedGameText('Game Mode', fontSize: 32),
                      const SizedBox(height: 6),
                      Text(
                        'Choose how you want to play',
                        style: TextStyle(
                          color: AppColors.cream.withValues(alpha: 0.9),
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 26),
                      _bigCard(
                        color: AppColors.orange,
                        edge: AppColors.orangeDeep,
                        icon: Icons.play_arrow_rounded,
                        title:
                            allDone ? 'Play Again' : 'Play Next Level',
                        subtitle: allDone
                            ? 'Campaign complete — replay any level!'
                            : 'Level ${nextLevel.id + 1} · ${nextLevel.title}',
                        onTap: _playNextLevel,
                      ),
                      const SizedBox(height: 16),
                      _bigCard(
                        color: AppColors.grassDark,
                        edge: const Color(0xFF356017),
                        icon: Icons.grid_view_rounded,
                        title: 'Levels',
                        subtitle:
                            '$completed / ${kCampaign.length} levels cleared',
                        onTap: _openLevels,
                      ),
                      const SizedBox(height: 16),
                      _bigCard(
                        color: AppColors.brownDark,
                        edge: const Color(0xFF3A2109),
                        icon: Icons.local_fire_department_rounded,
                        title: 'Chaos Run',
                        subtitle: 'Endless — how long can you last?',
                        onTap: _openChaosChooser,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _bigCard({
    required Color color,
    required Color edge,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return _PressableCard(
      color: color,
      edge: edge,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: Colors.white, size: 32),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                OutlinedGameText(
                  title,
                  fontSize: 22,
                  color: Colors.white,
                  textAlign: TextAlign.left,
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.92),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 30),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------------
  // Chaos difficulty chooser
  // --------------------------------------------------------------------------
  void _openChaosChooser() {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Chaos',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (context, anim, secondary) => const SizedBox.shrink(),
      transitionBuilder: (context, anim, secondary, child) {
        final curved = Curves.easeOutBack.transform(anim.value.clamp(0.0, 1.0));
        return Opacity(
          opacity: anim.value.clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 0.85 + curved * 0.15,
            child: Center(child: _chaosChooserPanel()),
          ),
        );
      },
    );
  }

  Widget _chaosChooserPanel() {
    final easyBest = Storage.instance.bestChaosScore(ChaosDifficulty.easy.name);
    final hardBest = Storage.instance.bestChaosScore(ChaosDifficulty.hard.name);
    return Material(
      type: MaterialType.transparency,
      child: Container(
        width: 320,
        margin: const EdgeInsets.symmetric(horizontal: 24),
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 26),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: AppColors.brownDark, width: 4),
          boxShadow: const [
            BoxShadow(color: Color(0x66000000), blurRadius: 20, offset: Offset(0, 10)),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            OutlinedGameText('Chaos Run', fontSize: 28, color: AppColors.orange),
            const SizedBox(height: 6),
            Text(
              'Endless — how many lanes can you juggle?',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.brown.withValues(alpha: 0.85),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 20),
            GameButton(
              label: 'EASY',
              icon: Icons.sentiment_satisfied_rounded,
              color: AppColors.grassDark,
              edge: const Color(0xFF356017),
              width: 250,
              onTap: () => _startChaos(ChaosDifficulty.easy),
            ),
            _bestLine('2 lanes', easyBest),
            const SizedBox(height: 6),
            GameButton(
              label: 'HARD',
              icon: Icons.local_fire_department_rounded,
              color: AppColors.orange,
              edge: AppColors.orangeDeep,
              width: 250,
              onTap: () => _startChaos(ChaosDifficulty.hard),
            ),
            _bestLine('4 lanes', hardBest),
          ],
        ),
      ),
    );
  }

  Widget _bestLine(String lanes, int best) {
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            lanes,
            style: TextStyle(
              color: AppColors.brown.withValues(alpha: 0.7),
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          if (best > 0) ...[
            const SizedBox(width: 8),
            const Icon(Icons.emoji_events_rounded, color: AppColors.star, size: 14),
            const SizedBox(width: 3),
            Text(
              '$best',
              style: const TextStyle(
                color: AppColors.brownDark,
                fontWeight: FontWeight.w900,
                fontSize: 13,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A large tappable card with the same chunky 3D edge as [GameButton].
class _PressableCard extends StatefulWidget {
  const _PressableCard({
    required this.child,
    required this.color,
    required this.edge,
    required this.onTap,
  });

  final Widget child;
  final Color color;
  final Color edge;
  final VoidCallback onTap;

  @override
  State<_PressableCard> createState() => _PressableCardState();
}

class _PressableCardState extends State<_PressableCard> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    const depth = 8.0;
    return GestureDetector(
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        transform: Matrix4.translationValues(0, _down ? depth : 0, 0),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.brownDark, width: 3),
          boxShadow: _down
              ? []
              : [
                  BoxShadow(color: widget.edge, offset: const Offset(0, depth)),
                  BoxShadow(
                    color: AppColors.brownDark,
                    offset: const Offset(0, depth + 3),
                  ),
                ],
        ),
        child: widget.child,
      ),
    );
  }
}
