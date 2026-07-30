import 'package:flutter/material.dart';

import '../../core/game_assets.dart';
import '../../core/storage.dart';
import '../../core/theme.dart';
import '../../game/level.dart';
import '../../widgets/app_background.dart';
import '../../widgets/player_avatar_card.dart';

/// The "Statistics" tab: a friendly overview of the player's progress.
class StatisticsTab extends StatelessWidget {
  const StatisticsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final s = Storage.instance;
    final count = kCampaign.length;
    final completed = s.levelsCompleted(count);
    final perfect = s.perfectLevels(count);
    final stars = s.totalStars(count);
    final maxStars = count * 3;
    final easyBest = s.bestChaosScore(ChaosDifficulty.easy.name);
    final hardBest = s.bestChaosScore(ChaosDifficulty.hard.name);

    return AppBackground(
      asset: AssetPaths.bgStats,
      scrim: 0.42,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              children: [
                Center(child: OutlinedGameText('Statistics', fontSize: 32)),
                const SizedBox(height: 20),
                const PlayerAvatarCard(),
                const SizedBox(height: 16),
                _card(
                  title: 'Campaign',
                  icon: Icons.flag_rounded,
                  iconColor: AppColors.orange,
                  children: [
                    _progressRow(
                      'Levels Cleared',
                      completed,
                      count,
                      AppColors.grassDark,
                    ),
                    const SizedBox(height: 14),
                    _progressRow(
                      'Stars Earned',
                      stars,
                      maxStars,
                      AppColors.star,
                    ),
                    const SizedBox(height: 14),
                    _statRow(
                      Icons.workspace_premium_rounded,
                      AppColors.orange,
                      'Perfect Levels',
                      '$perfect',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _card(
                  title: 'Chaos Run',
                  icon: Icons.local_fire_department_rounded,
                  iconColor: AppColors.orangeDeep,
                  children: [
                    _statRow(
                      Icons.sentiment_satisfied_rounded,
                      AppColors.grassDark,
                      'Best · Easy',
                      '$easyBest',
                    ),
                    const SizedBox(height: 14),
                    _statRow(
                      Icons.whatshot_rounded,
                      AppColors.orange,
                      'Best · Hard',
                      '$hardBest',
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _card(
                  title: 'Lifetime',
                  icon: Icons.timeline_rounded,
                  iconColor: AppColors.brown,
                  children: [
                    _statRow(
                      Icons.sports_esports_rounded,
                      AppColors.brown,
                      'Games Played',
                      '${s.gamesPlayed}',
                    ),
                    const SizedBox(height: 14),
                    _statRow(
                      Icons.egg_alt_rounded,
                      AppColors.yellowDeep,
                      'Hens Delivered',
                      '${s.totalDeliveries}',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _card({
    required String title,
    required IconData icon,
    required Color iconColor,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.brownDark, width: 4),
        boxShadow: const [
          BoxShadow(color: Color(0x55000000), blurRadius: 12, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 20),
              ),
              const SizedBox(width: 10),
              OutlinedGameText(
                title,
                fontSize: 20,
                color: AppColors.orange,
                strokeColor: AppColors.brownDark,
                strokeWidth: 3.5,
                textAlign: TextAlign.left,
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _statRow(IconData icon, Color color, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.brownDark,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.orangeDeep,
            fontWeight: FontWeight.w900,
            fontSize: 18,
          ),
        ),
      ],
    );
  }

  Widget _progressRow(String label, int value, int total, Color color) {
    final frac = total == 0 ? 0.0 : (value / total).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: AppColors.brownDark,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
            Text(
              '$value / $total',
              style: const TextStyle(
                color: AppColors.orangeDeep,
                fontWeight: FontWeight.w900,
                fontSize: 15,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: frac),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) {
              return LinearProgressIndicator(
                value: v,
                minHeight: 12,
                backgroundColor: AppColors.brown.withValues(alpha: 0.18),
                valueColor: AlwaysStoppedAnimation(color),
              );
            },
          ),
        ),
      ],
    );
  }
}
