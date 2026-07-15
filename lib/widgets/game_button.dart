import 'package:flutter/material.dart';

import '../core/haptics.dart';
import '../core/theme.dart';

/// A chunky, tactile button with a press "squash" and a 3D bottom edge, to
/// match the cartoon farm identity.
class GameButton extends StatefulWidget {
  const GameButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color = AppColors.orange,
    this.edge = AppColors.orangeDeep,
    this.textColor = Colors.white,
    this.width,
    this.height = 66,
    this.fontSize = 24,
    this.enabled = true,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final Color color;
  final Color edge;
  final Color textColor;
  final double? width;
  final double height;
  final double fontSize;
  final bool enabled;

  @override
  State<GameButton> createState() => _GameButtonState();
}

class _GameButtonState extends State<GameButton> {
  bool _down = false;

  void _setDown(bool v) {
    if (!widget.enabled) return;
    setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final depth = widget.height * 0.13;
    final opacity = widget.enabled ? 1.0 : 0.5;
    return Opacity(
      opacity: opacity,
      child: GestureDetector(
        onTapDown: (_) => _setDown(true),
        onTapUp: (_) => _setDown(false),
        onTapCancel: () => _setDown(false),
        onTap: widget.enabled
            ? () {
                Haptics.light();
                widget.onTap();
              }
            : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          width: widget.width,
          height: widget.height,
          transform: Matrix4.translationValues(0, _down ? depth : 0, 0),
          decoration: BoxDecoration(
            color: widget.color,
            borderRadius: BorderRadius.circular(widget.height * 0.32),
            border: Border.all(color: AppColors.brownDark, width: 3),
            boxShadow: _down
                ? []
                : [
                    BoxShadow(
                      color: widget.edge,
                      offset: Offset(0, depth),
                    ),
                    BoxShadow(
                      color: AppColors.brownDark,
                      offset: Offset(0, depth + 3),
                    ),
                  ],
          ),
          child: Center(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, color: widget.textColor, size: widget.fontSize + 4),
                  const SizedBox(width: 10),
                ],
                OutlinedGameText(
                  widget.label,
                  fontSize: widget.fontSize,
                  color: widget.textColor,
                  strokeColor: AppColors.brownDark,
                  strokeWidth: 4,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Small round icon button (pause, back, sound...).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 52,
    this.color = AppColors.cream,
    this.iconColor = AppColors.brownDark,
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final Color color;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Haptics.light();
        onTap();
      },
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.brownDark, width: 3),
          boxShadow: const [
            BoxShadow(color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 3)),
          ],
        ),
        child: Icon(icon, color: iconColor, size: size * 0.5),
      ),
    );
  }
}
