import 'package:flutter/material.dart';

import '../../core/game_assets.dart';
import '../../core/theme.dart';
import '../../widgets/app_background.dart';
import '../../widgets/game_button.dart';
import '../root_tab_scaffold.dart';
import '../webview_screen.dart';

/// The main menu tab: logo plus the primary navigation buttons.
class MenuTab extends StatefulWidget {
  const MenuTab({super.key, required this.onSelectTab});

  final ValueChanged<AppTab> onSelectTab;

  @override
  State<MenuTab> createState() => _MenuTabState();
}

class _MenuTabState extends State<MenuTab> with SingleTickerProviderStateMixin {
  late final AnimationController _bob;

  @override
  void initState() {
    super.initState();
    _bob = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  void _openWeb(String title, String url) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => WebViewScreen(title: title, url: url),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AppBackground(
      scrim: 0.22,
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final contentW =
                constraints.maxWidth < 420 ? constraints.maxWidth : 420.0;
            return Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(28, 20, 28, 20),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: contentW),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AnimatedBuilder(
                            animation: _bob,
                            builder: (context, child) {
                              final dy = (_bob.value - 0.5) * 14;
                              return Transform.translate(
                                offset: Offset(0, dy),
                                child: child,
                              );
                            },
                            child: Image.asset(
                              AssetPaths.logo,
                              width: contentW * 0.82,
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(height: 28),
                          GameButton(
                            label: 'PLAY',
                            icon: Icons.play_arrow_rounded,
                            width: contentW * 0.8,
                            height: 70,
                            fontSize: 28,
                            onTap: () => widget.onSelectTab(AppTab.gameMode),
                          ),
                          const SizedBox(height: 14),
                          GameButton(
                            label: 'STATISTICS',
                            icon: Icons.bar_chart_rounded,
                            color: AppColors.grassDark,
                            edge: const Color(0xFF356017),
                            width: contentW * 0.8,
                            height: 58,
                            fontSize: 20,
                            onTap: () => widget.onSelectTab(AppTab.statistics),
                          ),
                          const SizedBox(height: 14),
                          GameButton(
                            label: 'HOW TO PLAY',
                            icon: Icons.help_outline_rounded,
                            color: AppColors.yellowDeep,
                            edge: const Color(0xFFC9860A),
                            width: contentW * 0.8,
                            height: 58,
                            fontSize: 20,
                            onTap: () => widget.onSelectTab(AppTab.howTo),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: GameButton(
                                  label: 'PRIVACY',
                                  icon: Icons.privacy_tip_rounded,
                                  color: AppColors.brown,
                                  edge: AppColors.brownDark,
                                  height: 52,
                                  fontSize: 15,
                                  onTap: () => _openWeb(
                                    'Privacy Policy',
                                    WebViewScreen.privacyUrl,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: GameButton(
                                  label: 'SUPPORT',
                                  icon: Icons.support_agent_rounded,
                                  color: AppColors.brown,
                                  edge: AppColors.brownDark,
                                  height: 52,
                                  fontSize: 15,
                                  onTap: () => _openWeb(
                                    'Support',
                                    WebViewScreen.supportUrl,
                                  ),
                                ),
                              ),
                            ],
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
}
