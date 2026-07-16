import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/haptics.dart';
import '../core/storage.dart';
import '../core/theme.dart';
import '../game/game_engine.dart';
import '../game/game_painter.dart';
import '../game/level.dart';
import '../widgets/game_button.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({
    super.key,
    required this.mode,
    this.levelId = 0,
    this.chaosDifficulty = ChaosDifficulty.hard,
  });

  final GameMode mode;
  final int levelId;
  final ChaosDifficulty chaosDifficulty;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late final GameEngine _engine;
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  bool _started = false;
  GamePhase _phase = GamePhase.ready;
  Size _size = Size.zero;

  Level? get _level =>
      widget.mode == GameMode.campaign ? kCampaign[widget.levelId] : null;

  @override
  void initState() {
    super.initState();
    _engine = GameEngine()
      ..configure(
        mode: widget.mode,
        level: _level,
        chaosDifficulty: widget.chaosDifficulty,
      );
    _engine.addListener(_onEngine);
    _ticker = createTicker(_onTick);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _engine.removeListener(_onEngine);
    _engine.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    if (_last == Duration.zero) {
      _last = elapsed;
      return;
    }
    var dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (dt > 0.05) dt = 0.05; // clamp after stalls
    _engine.update(dt);
  }

  void _onEngine() {
    if (_engine.phase != _phase) {
      _phase = _engine.phase;
      if (_phase == GamePhase.won) _handleWin();
      if (_phase == GamePhase.lost) _handleLose();
      if (mounted) setState(() {});
    }
  }

  Future<void> _handleWin() async {
    Haptics.medium();
    if (!_size.isEmpty) _engine.particles.confettiRain(_size);
    await Storage.instance.recordGameEnd(deliveries: _engine.delivered);
    if (widget.mode == GameMode.campaign) {
      final lvl = widget.levelId;
      await Storage.instance.setStarsForLevel(lvl, _engine.earnedStars);
      if (lvl + 1 < kCampaign.length) {
        await Storage.instance.unlockLevel(lvl + 1);
      }
    }
  }

  Future<void> _handleLose() async {
    await Storage.instance.recordGameEnd(deliveries: _engine.delivered);
    if (widget.mode == GameMode.chaos) {
      await Storage.instance
          .setBestChaosScore(widget.chaosDifficulty.name, _engine.score);
    }
  }

  void _restart() {
    setState(() {
      _phase = GamePhase.ready;
      _engine.configure(
        mode: widget.mode,
        level: _level,
        chaosDifficulty: widget.chaosDifficulty,
      );
      _engine.setSize(_size);
      _engine.start();
      _phase = _engine.phase;
    });
  }

  void _startIfNeeded(Size size) {
    _size = size;
    _engine.setSize(size);
    if (!_started) {
      _started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _engine.start();
        _phase = _engine.phase;
        _ticker.start();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.grassDark,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          _startIfNeeded(size);
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => _engine.handleTapDown(d.localPosition),
                  child: CustomPaint(painter: GamePainter(_engine)),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: _hud(),
                ),
              ),
              _countdownOverlay(),
              if (_phase == GamePhase.paused) _pauseOverlay(),
              if (_phase == GamePhase.won) _winOverlay(),
              if (_phase == GamePhase.lost) _loseOverlay(),
            ],
          );
        },
      ),
    );
  }

  // --------------------------------------------------------------------------
  // Countdown
  // --------------------------------------------------------------------------
  Widget _countdownOverlay() {
    return AnimatedBuilder(
      animation: _engine,
      builder: (context, _) {
        final cd = _engine.countdown;
        final go = _engine.goFlash;
        if (cd <= 0 && go <= 0) return const SizedBox.shrink();

        final showGo = cd <= 0 && go > 0;
        final label = showGo ? 'GO!' : '${cd.ceil()}';
        // Each number pops in via its own animation, keyed by its value.
        return IgnorePointer(
          child: Center(
            child: TweenAnimationBuilder<double>(
              key: ValueKey(label),
              tween: Tween(begin: 0.4, end: 1),
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutBack,
              builder: (context, scale, child) {
                final opacity = showGo ? go.clamp(0.0, 1.0) : 1.0;
                return Opacity(
                  opacity: opacity,
                  child: Transform.scale(scale: scale, child: child),
                );
              },
              child: OutlinedGameText(
                label,
                fontSize: showGo ? 92 : 120,
                color: showGo ? AppColors.grass : AppColors.cream,
                strokeColor: AppColors.brownDark,
                strokeWidth: 10,
              ),
            ),
          ),
        );
      },
    );
  }

  // --------------------------------------------------------------------------
  // HUD
  // --------------------------------------------------------------------------
  Widget _hud() {
    return AnimatedBuilder(
      animation: _engine,
      builder: (context, _) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RoundIconButton(
              icon: Icons.pause_rounded,
              onTap: () {
                if (_engine.phase == GamePhase.running) _engine.pause();
              },
            ),
            const Spacer(),
            _hudCenter(),
            const Spacer(),
            const SizedBox(width: 52),
          ],
        );
      },
    );
  }

  Widget _hudCenter() {
    if (widget.mode == GameMode.campaign) {
      final lvl = kCampaign[widget.levelId];
      return _hudPill(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Level ${lvl.id + 1} · ${lvl.title}',
              style: const TextStyle(
                color: AppColors.cream,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${_engine.delivered} / ${_engine.totalToDeliver}',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 18,
              ),
            ),
          ],
        ),
      );
    }
    return _hudPill(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.egg_alt_rounded, color: AppColors.yellow, size: 20),
          const SizedBox(width: 8),
          Text(
            '${_engine.score}',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 22,
            ),
          ),
          const SizedBox(width: 12),
          const Icon(Icons.emoji_events_rounded, color: AppColors.star, size: 18),
          const SizedBox(width: 6),
          Text(
            '${Storage.instance.bestChaosScore(widget.chaosDifficulty.name)}',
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

  Widget _hudPill({required Widget child}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.brownDark.withValues(alpha: 0.68),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cream, width: 2),
      ),
      child: child,
    );
  }

  // --------------------------------------------------------------------------
  // Overlays
  // --------------------------------------------------------------------------
  Widget _scrim({required Widget child}) {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.55),
        child: Center(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel({required List<Widget> children}) {
    return Container(
      width: 320,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.brownDark, width: 4),
        boxShadow: const [
          BoxShadow(color: Color(0x66000000), blurRadius: 20, offset: Offset(0, 10)),
        ],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }

  Widget _pauseOverlay() {
    return _scrim(
      child: _panel(
        children: [
          OutlinedGameText('Paused', fontSize: 32, color: AppColors.orange),
          const SizedBox(height: 24),
          GameButton(
            label: 'RESUME',
            icon: Icons.play_arrow_rounded,
            width: 240,
            onTap: _engine.resume,
          ),
          const SizedBox(height: 14),
          GameButton(
            label: 'RESTART',
            icon: Icons.refresh_rounded,
            color: AppColors.yellowDeep,
            edge: const Color(0xFFC9860A),
            width: 240,
            onTap: _restart,
          ),
          const SizedBox(height: 14),
          GameButton(
            label: 'MENU',
            icon: Icons.home_rounded,
            color: AppColors.grassDark,
            edge: const Color(0xFF356017),
            width: 240,
            onTap: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _winOverlay() {
    final stars = _engine.earnedStars;
    final hasNext =
        widget.mode == GameMode.campaign && widget.levelId + 1 < kCampaign.length;
    return _scrim(
      child: _panel(
        children: [
          OutlinedGameText('Well Done!', fontSize: 30, color: AppColors.grassDark),
          const SizedBox(height: 18),
          _StarRow(stars: stars),
          const SizedBox(height: 22),
          if (hasNext)
            GameButton(
              label: 'NEXT',
              icon: Icons.arrow_forward_rounded,
              width: 240,
              onTap: () {
                Navigator.of(context).pushReplacement(MaterialPageRoute(
                  builder: (_) => GameScreen(
                    mode: GameMode.campaign,
                    levelId: widget.levelId + 1,
                  ),
                ));
              },
            ),
          if (hasNext) const SizedBox(height: 14),
          GameButton(
            label: 'REPLAY',
            icon: Icons.refresh_rounded,
            color: AppColors.yellowDeep,
            edge: const Color(0xFFC9860A),
            width: 240,
            onTap: _restart,
          ),
          const SizedBox(height: 14),
          GameButton(
            label: 'LEVELS',
            icon: Icons.grid_view_rounded,
            color: AppColors.grassDark,
            edge: const Color(0xFF356017),
            width: 240,
            onTap: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }

  Widget _loseOverlay() {
    final isChaos = widget.mode == GameMode.chaos;
    return _scrim(
      child: _panel(
        children: [
          OutlinedGameText(
            isChaos ? 'Game Over' : 'Crash!',
            fontSize: 32,
            color: AppColors.danger,
          ),
          const SizedBox(height: 12),
          if (isChaos) ...[
            Text(
              'Hens delivered',
              style: TextStyle(
                color: AppColors.brown.withValues(alpha: 0.8),
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            OutlinedGameText('${_engine.score}', fontSize: 40, color: AppColors.orange),
            const SizedBox(height: 4),
            Text(
              'Best: ${Storage.instance.bestChaosScore(widget.chaosDifficulty.name)}',
              style: const TextStyle(
                color: AppColors.brown,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 18),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              'Two hens bumped in the crossing!',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.brown.withValues(alpha: 0.85),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 20),
          ],
          GameButton(
            label: 'TRY AGAIN',
            icon: Icons.refresh_rounded,
            width: 240,
            onTap: _restart,
          ),
          const SizedBox(height: 14),
          GameButton(
            label: isChaos ? 'MENU' : 'LEVELS',
            icon: isChaos ? Icons.home_rounded : Icons.grid_view_rounded,
            color: AppColors.grassDark,
            edge: const Color(0xFF356017),
            width: 240,
            onTap: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _StarRow extends StatelessWidget {
  const _StarRow({required this.stars});
  final int stars;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(3, (i) {
        final earned = i < stars;
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: earned ? 1 : 0.7),
          duration: Duration(milliseconds: 350 + i * 180),
          curve: Curves.elasticOut,
          builder: (context, v, _) {
            return Transform.scale(
              scale: earned ? v : 1,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: i == 1 ? 0 : 10),
                child: Icon(
                  earned ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: earned ? AppColors.star : AppColors.brown.withValues(alpha: 0.4),
                  size: i == 1 ? 68 : 54,
                ),
              ),
            );
          },
        );
      }),
    );
  }
}
