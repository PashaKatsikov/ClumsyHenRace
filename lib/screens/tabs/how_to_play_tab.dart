import 'package:flutter/material.dart';

import '../../core/game_assets.dart';
import '../../core/theme.dart';
import '../../widgets/app_background.dart';
import '../../widgets/game_button.dart';
import '../how_to_play_screen.dart';
import '../root_tab_scaffold.dart';

/// The "How to Play" tab: the illustrated rules, always available.
class HowToPlayTab extends StatelessWidget {
  const HowToPlayTab({super.key, required this.onSelectTab});

  final ValueChanged<AppTab> onSelectTab;

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      asset: AssetPaths.bgHow,
      scrim: 0.45,
      child: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Center(
                child: OutlinedGameText('How to Play', fontSize: 30),
              ),
            ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                    children: [
                      const HowToPlayCards(),
                      const SizedBox(height: 18),
                      GameButton(
                        label: "LET'S PLAY!",
                        icon: Icons.play_arrow_rounded,
                        onTap: () => onSelectTab(AppTab.gameMode),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
