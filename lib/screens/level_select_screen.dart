import 'package:flutter/material.dart';

import '../core/game_assets.dart';
import '../core/haptics.dart';
import '../core/storage.dart';
import '../core/theme.dart';
import '../game/level.dart';
import '../widgets/game_button.dart';
import 'game_screen.dart';

class LevelSelectScreen extends StatefulWidget {
  const LevelSelectScreen({super.key});

  @override
  State<LevelSelectScreen> createState() => _LevelSelectScreenState();
}

class _LevelSelectScreenState extends State<LevelSelectScreen> {
  void _openLevel(int id) {
    Navigator.of(context)
        .push(MaterialPageRoute(
          builder: (_) => GameScreen(mode: GameMode.campaign, levelId: id),
        ))
        .then((_) => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    final storage = Storage.instance;
    final totalStars = storage.totalStars(kCampaign.length);

    // Group levels by chapter, preserving order.
    final chapters = <Chapter, List<Level>>{};
    for (final lvl in kCampaign) {
      chapters.putIfAbsent(lvl.chapter, () => []).add(lvl);
    }

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(AssetPaths.bg, fit: BoxFit.cover),
          Container(color: Colors.black.withValues(alpha: 0.30)),
          SafeArea(
            child: Column(
              children: [
                _header(totalStars),
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                        children: [
                          for (final entry in chapters.entries) ...[
                            _chapterTitle(entry.key),
                            const SizedBox(height: 12),
                            _levelGrid(entry.value, storage),
                            const SizedBox(height: 24),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(int totalStars) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: Row(
        children: [
          RoundIconButton(
            icon: Icons.arrow_back_rounded,
            onTap: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Center(
              child: OutlinedGameText('Levels', fontSize: 30),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.brownDark.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.cream, width: 2),
            ),
            child: Row(
              children: [
                const Icon(Icons.star_rounded, color: AppColors.star, size: 20),
                const SizedBox(width: 6),
                Text(
                  '$totalStars',
                  style: const TextStyle(
                    color: AppColors.cream,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _chapterTitle(Chapter chapter) {
    IconData icon;
    switch (chapter) {
      case Chapter.morning:
        icon = Icons.wb_twilight;
        break;
      case Chapter.day:
        icon = Icons.wb_sunny;
        break;
      case Chapter.sunset:
        icon = Icons.brightness_4;
        break;
      case Chapter.night:
        icon = Icons.nightlight_round;
        break;
    }
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(6),
          decoration: const BoxDecoration(
            color: AppColors.orange,
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
        const SizedBox(width: 10),
        OutlinedGameText(chapter.label, fontSize: 22, color: AppColors.cream),
      ],
    );
  }

  Widget _levelGrid(List<Level> levels, Storage storage) {
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 14,
      crossAxisSpacing: 14,
      childAspectRatio: 1,
      children: [
        for (final lvl in levels) _levelTile(lvl, storage),
      ],
    );
  }

  Widget _levelTile(Level lvl, Storage storage) {
    final unlocked = lvl.id <= storage.maxUnlockedLevel;
    final stars = storage.starsForLevel(lvl.id);

    return GestureDetector(
      onTap: unlocked
          ? () {
              Haptics.light();
              _openLevel(lvl.id);
            }
          : () => Haptics.selection(),
      child: Container(
        decoration: BoxDecoration(
          color: unlocked ? AppColors.cream : AppColors.brown.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.brownDark, width: 3),
          boxShadow: const [
            BoxShadow(color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 3)),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (unlocked)
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 10),
                  OutlinedGameText(
                    '${lvl.id + 1}',
                    fontSize: 34,
                    color: AppColors.orange,
                    strokeColor: AppColors.brownDark,
                    strokeWidth: 4,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(3, (i) {
                      return Icon(
                        i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
                        color: i < stars ? AppColors.star : AppColors.brown.withValues(alpha: 0.5),
                        size: 18,
                      );
                    }),
                  ),
                ],
              )
            else
              const Icon(Icons.lock_rounded, color: AppColors.cream, size: 34),
          ],
        ),
      ),
    );
  }
}
