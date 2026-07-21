import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/game_assets.dart';
import '../core/theme.dart';
import '../relay/core/relay_models.dart';
import '../relay/lane_router.dart';
import '../relay/pages/consent_screen.dart';
import '../relay/pages/no_link_screen.dart';
import '../relay/pages/portal_view.dart';
import 'root_tab_scaffold.dart';

/// First screen shown at launch. Adapts to portrait/landscape, preloads all
/// gameplay images and drives a left-to-right progress bar that only reaches
/// 100% at the very moment before routing.
///
/// While the splash is visible, the relay [LaneRouter] runs the
/// attribution → config pipeline in the background. Organic / unattributed
/// users (and App Store reviewers) route straight into the game exactly as
/// before; attributed users route into the gray portal instead.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key, this.router});

  final LaneRouter? router;

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  double _target = 0.06;
  bool _launching = false;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final started = DateTime.now();

    // Kick off the relay decision in parallel with asset preload so the game
    // path is not delayed beyond the network round-trip it already needs.
    final decision = _resolveLane();

    await GameImages.preload(onProgress: (p) {
      if (!mounted) return;
      // Real work maps to 8%..88%; the last stretch is reserved for launch.
      setState(() => _target = 0.08 + p * 0.80);
    });

    // Keep the splash visible for a comfortable minimum so it never flashes.
    final elapsed = DateTime.now().difference(started);
    const minVisible = Duration(milliseconds: 1400);
    if (elapsed < minVisible) {
      await Future<void>.delayed(minVisible - elapsed);
    }
    if (!mounted) return;

    // Snap to a full bar right before launch, then hold briefly so the player
    // actually sees it complete.
    setState(() {
      _launching = true;
      _target = 1.0;
    });
    await Future<void>.delayed(const Duration(milliseconds: 650));

    final target = await decision;
    if (!mounted) return;
    await _open(target);
  }

  Future<LaneTarget> _resolveLane() async {
    final router = widget.router;
    if (router == null) return const NativeLane();
    try {
      return await router.decide(onProgress: (_) {});
    } catch (_) {
      return const NativeLane();
    }
  }

  Future<void> _open(LaneTarget target) async {
    if (_navigated) return;
    _navigated = true;
    final router = widget.router;

    // Organic / gate disabled → the game, exactly as the standalone build.
    if (target is NativeLane || router == null) {
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 500),
          pageBuilder: (context, animation, secondary) =>
              const RootTabScaffold(),
          transitionsBuilder: (context, anim, secondary, child) =>
              FadeTransition(opacity: anim, child: child),
        ),
      );
      return;
    }

    if (target is OfflineLane) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => NoLinkScreen(
            probe: router.probe,
            retryBuilder: (_) => LoadingScreen(router: router),
          ),
        ),
      );
      return;
    }

    if (target is PortalLane) {
      Widget portalBuilder(BuildContext _) => PortalView(
        url: target.url,
        coldLaunch: target.coldLaunch,
        store: router.store,
        probe: router.probe,
        beacon: router.beacon,
        agent: router.agent,
      );

      if (router.store.shouldShowPushInvite &&
          await router.beacon.canOfferPermission()) {
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => ConsentScreen(
              store: router.store,
              beacon: router.beacon,
              nextBuilder: portalBuilder,
            ),
          ),
        );
      } else {
        if (!mounted) return;
        Navigator.of(
          context,
        ).pushReplacement(MaterialPageRoute<void>(builder: portalBuilder));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPortrait =
        MediaQuery.of(context).orientation == Orientation.portrait;
    final bg = isPortrait
        ? AssetPaths.loadingVertical
        : AssetPaths.loadingHorizontal;
    final size = MediaQuery.of(context).size;
    final shortest = size.shortestSide;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(bg, fit: BoxFit.cover),
          // Warm scrim so the logo and bar read on any background.
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(alpha: 0.10),
                  Colors.black.withValues(alpha: 0.05),
                  Colors.black.withValues(alpha: 0.45),
                ],
                stops: const [0, 0.55, 1],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isPortrait ? 32 : 80,
                vertical: isPortrait ? 24 : 14,
              ),
              child: Column(
                children: [
                  // The logo flexes to fill the available height so it can
                  // shrink on short landscape screens without overflowing.
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth:
                              isPortrait ? shortest * 0.82 : shortest * 0.7,
                        ),
                        child: Image.asset(
                          AssetPaths.logo,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: isPortrait ? 12 : 8),
                  _LoadingText(launching: _launching),
                  SizedBox(height: isPortrait ? 14 : 10),
                  _WoodProgressBar(target: _target),
                  SizedBox(height: isPortrait ? 24 : 8),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadingText extends StatefulWidget {
  const _LoadingText({required this.launching});
  final bool launching;

  @override
  State<_LoadingText> createState() => _LoadingTextState();
}

class _LoadingTextState extends State<_LoadingText> {
  Timer? _timer;
  int _dots = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 380), (_) {
      if (!mounted) return;
      setState(() => _dots = (_dots + 1) % 4);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.launching ? 'Ready' : 'Loading';
    return OutlinedGameText(
      '$label${'.' * _dots}',
      fontSize: 26,
      color: AppColors.cream,
      strokeColor: AppColors.brownDark,
      strokeWidth: 4,
    );
  }
}

class _WoodProgressBar extends StatelessWidget {
  const _WoodProgressBar({required this.target});
  final double target;

  @override
  Widget build(BuildContext context) {
    const height = 26.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return Container(
          height: height,
          decoration: BoxDecoration(
            color: AppColors.brownDark,
            borderRadius: BorderRadius.circular(height),
            border: Border.all(color: AppColors.brownDark, width: 3),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Stack(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.brown.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(height),
                  ),
                  child: const SizedBox.expand(),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: target.clamp(0.0, 1.0)),
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOut,
                    builder: (context, value, _) {
                      return Container(
                        width: (width - 8) * value,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [AppColors.yellow, AppColors.orange],
                          ),
                          borderRadius: BorderRadius.circular(height),
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.orange.withValues(alpha: 0.6),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
