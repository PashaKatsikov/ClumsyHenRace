import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../wire/chime_center.dart';
import '../wire/coop_vault.dart';

/// In-app invite shown once before the OS notification prompt.
///
/// Accepting raises the system dialog; skipping (or a refusal) starts the
/// cooldown. Either way the launch continues to [nextBuilder] — the invite is
/// never a dead end.
class ChimeInvite extends StatefulWidget {
  const ChimeInvite({
    super.key,
    required this.vault,
    required this.chime,
    required this.nextBuilder,
  });

  final CoopVault vault;
  final ChimeCenter chime;
  final WidgetBuilder nextBuilder;

  @override
  State<ChimeInvite> createState() => _ChimeInviteState();
}

class _ChimeInviteState extends State<ChimeInvite> {
  static const String _portraitArt =
      'assets/additional_assets/Vertical_Notifications_Screen.webp';
  static const String _landscapeArt =
      'assets/additional_assets/Horizontal_Notifications_Screen.webp';

  bool _busy = false;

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

  Future<void> _accept() async {
    if (_busy) return;
    setState(() => _busy = true);
    final granted = await widget.chime.requestPermission();
    if (!granted) await widget.vault.snoozeInvite();
    _advance();
  }

  Future<void> _skip() async {
    if (_busy) return;
    setState(() => _busy = true);
    await widget.vault.snoozeInvite();
    _advance();
  }

  void _advance() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: widget.nextBuilder),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final wide = media.orientation == Orientation.landscape;
    final width = wide
        ? (media.size.width * 0.42).clamp(320.0, 560.0)
        : (media.size.width * 0.80).clamp(280.0, 440.0);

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
            alignment: Alignment(0, wide ? 0.80 : 0.90),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _InviteButton(
                  width: width,
                  height: wide ? 66 : 74,
                  fontSize: wide ? 22 : 25,
                  label: 'Accept',
                  primary: true,
                  busy: _busy,
                  onTap: _accept,
                ),
                SizedBox(height: wide ? 12 : 16),
                _InviteButton(
                  width: width * 0.9,
                  height: wide ? 58 : 64,
                  fontSize: wide ? 20 : 22,
                  label: 'Skip',
                  primary: false,
                  busy: false,
                  onTap: _skip,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InviteButton extends StatelessWidget {
  const _InviteButton({
    required this.width,
    required this.height,
    required this.fontSize,
    required this.label,
    required this.primary,
    required this.busy,
    required this.onTap,
  });

  final double width;
  final double height;
  final double fontSize;
  final String label;
  final bool primary;
  final bool busy;
  final VoidCallback onTap;

  static const List<Color> _primaryFill = <Color>[
    Color(0xFFFFCF4A),
    Color(0xFFFF7D2C),
  ];
  static const List<Color> _secondaryFill = <Color>[
    Color(0xFFFFA63D),
    Color(0xFFD94A2A),
  ];

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(height / 2);
    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            colors: primary ? _primaryFill : _secondaryFill,
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          border: Border.all(color: const Color(0xFF6E301B), width: 3),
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
                      dimension: 26,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.6,
                        color: Color(0xFF4A2315),
                      ),
                    )
                  : Text(
                      label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: const Color(0xFF3D1C12),
                        fontSize: fontSize,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                        height: 1,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
