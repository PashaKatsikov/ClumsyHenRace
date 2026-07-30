import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../wire/reach_sensor.dart';

/// Shown whenever the pipeline or the shell cannot reach the network.
///
/// Retry rebuilds the next screen with THIS page's own context — capturing the
/// parent's context in a closure would leave it defunct after the replacement
/// and throw on the first tap.
class SignalLostPage extends StatefulWidget {
  const SignalLostPage({
    super.key,
    required this.sensor,
    required this.retryBuilder,
    this.nestBuilder,
  });

  final ReachSensor sensor;
  final WidgetBuilder retryBuilder;

  /// When provided, the player can drop into the native game instead of
  /// waiting for the connection to come back.
  final WidgetBuilder? nestBuilder;

  @override
  State<SignalLostPage> createState() => _SignalLostPageState();
}

class _SignalLostPageState extends State<SignalLostPage> {
  static const String _portraitArt =
      'assets/additional_assets/Vertical_Nowifi_Screen.webp';
  static const String _landscapeArt =
      'assets/additional_assets/Horizontal_Nowifi_Screen.webp';

  bool _probing = false;
  bool _showStillOffline = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  Future<void> _retry() async {
    if (_probing) return;
    HapticFeedback.lightImpact();
    setState(() {
      _probing = true;
      _showStillOffline = false;
    });

    bool online;
    try {
      online = await widget.sensor.reachable();
    } catch (_) {
      online = false;
    }
    if (!mounted) return;

    if (online) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: widget.retryBuilder),
      );
      return;
    }
    setState(() {
      _probing = false;
      _showStillOffline = true;
    });
  }

  Future<void> _playOffline() async {
    final builder = widget.nestBuilder;
    if (builder == null) return;
    await SystemChrome.setPreferredOrientations(const <DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: builder),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final wide = media.orientation == Orientation.landscape;
    final buttonWidth = wide
        ? (media.size.width * 0.40).clamp(300.0, 520.0)
        : (media.size.width * 0.66).clamp(260.0, 420.0);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Image.asset(
            wide ? _landscapeArt : _portraitArt,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
          ),
          Align(
            alignment: Alignment(0, wide ? 0.82 : 0.80),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _StoneButton(
                  width: buttonWidth,
                  height: wide ? 70 : 74,
                  label: 'Retry',
                  icon: Icons.refresh_rounded,
                  busy: _probing,
                  onTap: _retry,
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  child: _showStillOffline
                      ? const Padding(
                          padding: EdgeInsets.only(top: 12),
                          child: Text(
                            'No connection yet',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              shadows: <Shadow>[
                                Shadow(color: Colors.black, blurRadius: 5),
                              ],
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                if (widget.nestBuilder != null) ...<Widget>[
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: _probing ? null : _playOffline,
                    child: const Text(
                      'Play offline',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        decoration: TextDecoration.underline,
                        decorationColor: Colors.white70,
                        shadows: <Shadow>[
                          Shadow(color: Colors.black, blurRadius: 6),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StoneButton extends StatelessWidget {
  const _StoneButton({
    required this.width,
    required this.height,
    required this.label,
    required this.icon,
    required this.busy,
    required this.onTap,
  });

  final double width;
  final double height;
  final String label;
  final IconData icon;
  final bool busy;
  final VoidCallback onTap;

  static const Color _ink = Color(0xFF422014);

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(34);
    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: const LinearGradient(
            colors: <Color>[Color(0xFFFFCC45), Color(0xFFFF762D)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          border: Border.all(color: const Color(0xFF61301C), width: 3),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Colors.black45,
              blurRadius: 12,
              offset: Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: radius,
            onTap: busy ? null : onTap,
            child: Center(
              child: busy
                  ? const SizedBox.square(
                      dimension: 28,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.8,
                        color: _ink,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(icon, color: _ink, size: 28),
                        const SizedBox(width: 10),
                        Text(
                          label,
                          style: const TextStyle(
                            color: _ink,
                            fontSize: 23,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
