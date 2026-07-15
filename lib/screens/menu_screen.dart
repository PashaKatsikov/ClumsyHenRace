import 'package:flutter/material.dart';

import '../core/game_assets.dart';
import '../core/haptics.dart';
import '../core/storage.dart';
import '../core/theme.dart';
import '../game/level.dart';
import '../widgets/game_button.dart';
import 'game_screen.dart';
import 'how_to_play_screen.dart';
import 'level_select_screen.dart';
import 'webview_screen.dart';

class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key});

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _bob;

  @override
  void initState() {
    super.initState();
    _bob = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);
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

  void _openHowToPlay() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => const HowToPlayScreen(),
    ));
  }

  void _startChaos(ChaosDifficulty difficulty) {
    Navigator.of(context).pop(); // close the chooser
    Navigator.of(context)
        .push(MaterialPageRoute(
          builder: (_) =>
              GameScreen(mode: GameMode.chaos, chaosDifficulty: difficulty),
        ))
        .then((_) => setState(() {}));
  }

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
            const SizedBox(height: 14),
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
      padding: const EdgeInsets.only(top: 6),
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
    final size = MediaQuery.of(context).size;
    // Keep menu content phone-sized and centred on wide screens (iPad).
    final contentW = size.width < 460 ? size.width : 460.0;
    final best = [
      Storage.instance.bestChaosScore(ChaosDifficulty.easy.name),
      Storage.instance.bestChaosScore(ChaosDifficulty.hard.name),
    ].reduce((a, b) => a > b ? a : b);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(AssetPaths.bg, fit: BoxFit.cover),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.05),
                  Colors.black.withValues(alpha: 0.25),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  AnimatedBuilder(
                    animation: _bob,
                    builder: (context, child) {
                      final dy = (_bob.value - 0.5) * 14;
                      return Transform.translate(offset: Offset(0, dy), child: child);
                    },
                    child: Image.asset(
                      AssetPaths.logo,
                      width: contentW * 0.86,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const Spacer(flex: 2),
                  GameButton(
                    label: 'PLAY',
                    icon: Icons.play_arrow_rounded,
                    width: contentW * 0.74,
                    height: 72,
                    fontSize: 28,
                    onTap: () {
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => const LevelSelectScreen(),
                      ));
                    },
                  ),
                  const SizedBox(height: 18),
                  GameButton(
                    label: 'CHAOS RUN',
                    icon: Icons.local_fire_department_rounded,
                    color: AppColors.grassDark,
                    edge: const Color(0xFF356017),
                    width: contentW * 0.74,
                    height: 62,
                    fontSize: 22,
                    onTap: _openChaosChooser,
                  ),
                  if (best > 0) ...[
                    const SizedBox(height: 14),
                    _bestBadge(best),
                  ],
                  const Spacer(flex: 3),
                  _bottomBar(),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bestBadge(int best) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.brownDark.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cream, width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.emoji_events_rounded, color: AppColors.star, size: 20),
          const SizedBox(width: 8),
          Text(
            'Best Chaos: $best',
            style: const TextStyle(
              color: AppColors.cream,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar() {
    final haptics = Storage.instance.hapticsEnabled;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        RoundIconButton(
          icon: Icons.help_outline_rounded,
          onTap: _openHowToPlay,
        ),
        const SizedBox(width: 16),
        RoundIconButton(
          icon: haptics ? Icons.vibration_rounded : Icons.do_not_disturb_on_rounded,
          onTap: () async {
            await Storage.instance.setHapticsEnabled(!haptics);
            Haptics.selection();
            setState(() {});
          },
        ),
        const SizedBox(width: 16),
        RoundIconButton(
          icon: Icons.privacy_tip_rounded,
          onTap: () => _openWeb('Privacy Policy', WebViewScreen.privacyUrl),
        ),
        const SizedBox(width: 16),
        RoundIconButton(
          icon: Icons.support_agent_rounded,
          onTap: () => _openWeb('Support', WebViewScreen.supportUrl),
        ),
      ],
    );
  }
}
