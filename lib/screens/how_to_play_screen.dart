import 'package:flutter/material.dart';

import '../core/game_assets.dart';
import '../core/theme.dart';
import '../widgets/game_button.dart';

/// Illustrated, scrollable rules screen. Shown from the menu and automatically
/// on the very first launch.
class HowToPlayScreen extends StatelessWidget {
  const HowToPlayScreen({super.key, this.firstRun = false});

  /// When true the primary button reads "LET'S PLAY!" instead of "GOT IT".
  final bool firstRun;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(AssetPaths.bg, fit: BoxFit.cover),
          Container(color: Colors.black.withValues(alpha: 0.45)),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Row(
                    children: [
                      RoundIconButton(
                        icon: Icons.arrow_back_rounded,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: Center(
                          child: OutlinedGameText('How to Play', fontSize: 26),
                        ),
                      ),
                      const SizedBox(width: 52),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                    children: [
                      _card(
                        children: [
                          _HenGoalRow(),
                          const _Divider(),
                          _StepRow(
                            icon: Icons.touch_app_rounded,
                            iconColor: AppColors.orange,
                            title: 'Tap to Stop & Go',
                            text:
                                'Tap a hen to make it stop. Tap again to let it keep walking.',
                          ),
                          const _Divider(),
                          _StepRow(
                            icon: Icons.warning_amber_rounded,
                            iconColor: AppColors.danger,
                            title: 'Avoid Crashes',
                            text:
                                'Never let two hens meet in the crossing. Time their steps so they take turns.',
                          ),
                          const _Divider(),
                          _StepRow(
                            icon: Icons.sentiment_very_dissatisfied_rounded,
                            iconColor: AppColors.brown,
                            title: 'They\'re Clumsy!',
                            text:
                                'Hens randomly stumble and slow down. Plan a little ahead.',
                          ),
                          const _Divider(),
                          _StepRow(
                            icon: Icons.star_rounded,
                            iconColor: AppColors.star,
                            title: 'Earn 3 Stars',
                            text:
                                'Deliver every hen quickly and smoothly to earn all three stars.',
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      _chaosCard(),
                      const SizedBox(height: 18),
                      GameButton(
                        label: firstRun ? "LET'S PLAY!" : 'GOT IT',
                        icon: Icons.check_rounded,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.brownDark, width: 4),
        boxShadow: const [
          BoxShadow(color: Color(0x55000000), blurRadius: 12, offset: Offset(0, 6)),
        ],
      ),
      child: Column(children: children),
    );
  }

  Widget _chaosCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
      decoration: BoxDecoration(
        color: AppColors.brownDark.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.star, width: 3),
        boxShadow: const [
          BoxShadow(color: Color(0x55000000), blurRadius: 12, offset: Offset(0, 6)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.local_fire_department_rounded,
                  color: AppColors.orange, size: 24),
              const SizedBox(width: 8),
              OutlinedGameText('Chaos Run Specials',
                  fontSize: 19, color: AppColors.star),
            ],
          ),
          const SizedBox(height: 12),
          _chaosRow(
            Icons.bolt_rounded,
            AppColors.yellow,
            'Speedy Chicks',
            'Tiny hens sometimes show up — they dash across much faster!',
          ),
          const SizedBox(height: 12),
          _chaosRow(
            Icons.flip_camera_android_rounded,
            AppColors.grass,
            'Lucky Somersault',
            'Now and then a hen backflips over danger and dodges a crash.',
          ),
          const SizedBox(height: 12),
          _chaosRow(
            Icons.slow_motion_video_rounded,
            AppColors.cream,
            'Slow-Mo Moment',
            'On a rare close call, time slows down for a dramatic beat.',
          ),
        ],
      ),
    );
  }

  Widget _chaosRow(IconData icon, Color color, String title, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.18),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.cream,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                text,
                style: TextStyle(
                  color: AppColors.cream.withValues(alpha: 0.85),
                  fontSize: 13,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();
  @override
  Widget build(BuildContext context) {
    return Divider(
      color: AppColors.brown.withValues(alpha: 0.25),
      height: 18,
      thickness: 1.5,
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.text,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.15),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: iconColor, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.brownDark,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  text,
                  style: TextStyle(
                    color: AppColors.brown.withValues(alpha: 0.9),
                    fontSize: 13.5,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The headline row: a hen, an arrow, and its matching feeder.
class _HenGoalRow extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(AssetPaths.henGinger, height: 58),
              const SizedBox(width: 6),
              const Icon(Icons.arrow_forward_rounded,
                  color: AppColors.orange, size: 30),
              const SizedBox(width: 6),
              Image.asset(AssetPaths.feederGinger, height: 46),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Guide every hen to the feeder that matches its colour.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.brownDark,
              fontWeight: FontWeight.w800,
              fontSize: 15,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}
