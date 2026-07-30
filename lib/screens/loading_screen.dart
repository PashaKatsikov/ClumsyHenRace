import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../coop/model/trail.dart';
import '../coop/screens/chime_invite.dart';
import '../coop/screens/outer_shell.dart';
import '../coop/screens/signal_lost.dart';
import '../coop/trail_planner.dart';
import '../core/game_assets.dart';
import '../core/theme.dart';
import 'root_tab_scaffold.dart';

/// First screen shown at launch. Adapts to portrait/landscape, preloads all
/// gameplay images and drives a left-to-right progress bar that only reaches
/// 100% at the very moment before routing.
///
/// While the splash is visible the [TrailPlanner] resolves where this launch
/// belongs. Organic and unattributed installs (and App Store reviewers) go
/// straight into the game exactly as a standalone build would.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key, this.planner});

  final TrailPlanner? planner;

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  /// Shortest time the splash stays up, so it never flashes past.
  static const Duration _minimumOnScreen = Duration(milliseconds: 1650);
  static const Duration _handOffPause = Duration(milliseconds: 420);

  // Two independent progress signals: asset preload (0..1) and the launch
  // decision (0..1). Combined in [_target] so the bar reflects both and can
  // only snap to full AFTER the network round-trip has actually finished.
  double _assetShare = 0;
  double _planShare = 0;
  bool _handingOff = false;
  bool _routed = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final startedAt = DateTime.now();

    // Runs alongside the asset preload so the game path is never delayed
    // beyond the round-trip it already has to make.
    final pending = _resolveStop();

    await GameImages.preload(onProgress: (value) {
      if (!mounted) return;
      setState(() => _assetShare = value.clamp(0.0, 1.0));
    });

    final stop = await pending;
    if (!mounted) return;
    setState(() => _planShare = 1);

    final elapsed = DateTime.now().difference(startedAt);
    if (elapsed < _minimumOnScreen) {
      await Future<void>.delayed(_minimumOnScreen - elapsed);
    }
    if (!mounted) return;

    setState(() => _handingOff = true);
    await Future<void>.delayed(_handOffPause);
    if (!mounted) return;
    await _routeTo(stop);
  }

  Future<TrailStop> _resolveStop() async {
    final planner = widget.planner;
    if (planner == null) return const NestStop();
    try {
      return await planner.plan(
        report: (value) {
          if (!mounted) return;
          setState(() => _planShare = value.clamp(0.0, 1.0));
        },
      );
    } catch (_) {
      return const NestStop();
    }
  }

  double get _target {
    // First 5% is the intro, the next 85% is real work, the rest is the
    // hand-off snap. The plan carries more weight than the preload because the
    // network round-trip is the slower half.
    final work = _assetShare * 0.35 + _planShare * 0.65;
    final base = 0.05 + work * 0.85;
    return _handingOff ? 1.0 : base.clamp(0.0, 0.94);
  }

  Future<void> _routeTo(TrailStop stop) async {
    if (_routed) return;
    _routed = true;

    final planner = widget.planner;
    if (planner == null) {
      await _enterGame();
      return;
    }

    Widget nest(BuildContext _) => const RootTabScaffold();

    switch (stop) {
      case NestStop():
        await _enterGame();

      case AdriftStop():
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => SignalLostPage(
              sensor: planner.sensor,
              nestBuilder: nest,
              retryBuilder: (_) => LoadingScreen(planner: planner),
            ),
          ),
        );

      case OuterStop(:final destination, :final fromColdTap):
        Widget shell(BuildContext _) => OuterShell(
          destination: destination,
          fromColdTap: fromColdTap,
          vault: planner.vault,
          sensor: planner.sensor,
          chime: planner.chime,
          identity: planner.identity,
          nestBuilder: nest,
        );

        final invite =
            planner.vault.inviteDue && await planner.chime.canInvite();
        if (!mounted) return;
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: invite
                ? (_) => ChimeInvite(
                    vault: planner.vault,
                    chime: planner.chime,
                    nextBuilder: shell,
                  )
                : shell,
          ),
        );
    }
  }

  Future<void> _enterGame() async {
    await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (context, animation, secondary) => const RootTabScaffold(),
        transitionsBuilder: (context, anim, secondary, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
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
                  _LoadingText(launching: _handingOff),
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
