import 'package:flutter/material.dart';

import '../core/haptics.dart';
import '../core/storage.dart';
import 'how_to_play_screen.dart';
import 'tabs/game_mode_tab.dart';
import 'tabs/how_to_play_tab.dart';
import 'tabs/menu_tab.dart';
import 'tabs/statistics_tab.dart';

/// The four persistent, iOS-style bottom tabs.
enum AppTab { menu, gameMode, statistics, howTo }

/// Height reserved at the bottom of every tab for the floating tab bar (the
/// device safe-area inset is added on top of this).
const double _kBarHeight = 60;
const double _kBarGap = 10;
const double kTabBarReserve = _kBarHeight + _kBarGap;

/// Root shell that hosts the four tabs with a floating, iOS-style bottom tab
/// bar. Detail screens (levels, the game, web pages) are pushed on top of this
/// and cover the bar, matching native iOS navigation.
class RootTabScaffold extends StatefulWidget {
  const RootTabScaffold({super.key, this.initialTab = AppTab.menu});

  final AppTab initialTab;

  @override
  State<RootTabScaffold> createState() => _RootTabScaffoldState();
}

class _RootTabScaffoldState extends State<RootTabScaffold> {
  late AppTab _tab = widget.initialTab;

  @override
  void initState() {
    super.initState();
    _maybeShowTutorial();
  }

  Future<void> _maybeShowTutorial() async {
    if (Storage.instance.hasSeenTutorial) return;
    await Storage.instance.setSeenTutorial();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => const HowToPlayScreen(firstRun: true),
      ));
    });
  }

  void _select(AppTab tab) {
    if (tab == _tab) return;
    Haptics.selection();
    setState(() => _tab = tab);
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    return Scaffold(
      body: Stack(
        children: [
          // Tabs fill the whole screen (so the farm background shows through
          // the glass bar), but reserve room at the bottom for the bar.
          Positioned.fill(
            child: MediaQuery(
              data: mq.copyWith(
                padding: mq.padding.copyWith(
                  bottom: mq.padding.bottom + kTabBarReserve,
                ),
              ),
              child: IndexedStack(
                index: _tab.index,
                children: [
                  MenuTab(onSelectTab: _select),
                  GameModeTab(onSelectTab: _select),
                  const StatisticsTab(),
                  HowToPlayTab(onSelectTab: _select),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _FloatingTabBar(
              current: _tab,
              onSelect: _select,
            ),
          ),
        ],
      ),
    );
  }
}

class _FloatingTabBar extends StatelessWidget {
  const _FloatingTabBar({
    required this.current,
    required this.onSelect,
  });

  final AppTab current;
  final ValueChanged<AppTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final bar = Container(
      height: _kBarHeight,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          _item(AppTab.menu, Icons.home_rounded, Icons.home_outlined, 'Menu'),
          _item(AppTab.gameMode, Icons.sports_esports_rounded,
              Icons.sports_esports_outlined, 'Game'),
          _item(AppTab.statistics, Icons.insert_chart_rounded,
              Icons.insert_chart_outlined_rounded, 'Stats'),
          _item(AppTab.howTo, Icons.help_rounded, Icons.help_outline_rounded,
              'How to'),
        ],
      ),
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, _kBarGap),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: bar,
          ),
        ),
      ),
    );
  }

  Widget _item(
      AppTab tab, IconData activeIcon, IconData inactiveIcon, String label) {
    final selected = tab == current;
    final color =
        selected ? Colors.black : Colors.black.withValues(alpha: 0.45);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onSelect(tab),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
          decoration: BoxDecoration(
            color: selected
                ? Colors.black.withValues(alpha: 0.07)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(selected ? activeIcon : inactiveIcon, color: color, size: 23),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
