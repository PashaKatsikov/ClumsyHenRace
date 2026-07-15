import 'package:flutter/material.dart';

/// Central palette + text styles that give the whole game a cohesive,
/// warm "sunny farm" identity matching the logo and icon.
class AppColors {
  AppColors._();

  static const Color orange = Color(0xFFF6821F);
  static const Color orangeDeep = Color(0xFFE0530E);
  static const Color yellow = Color(0xFFFFC42B);
  static const Color yellowDeep = Color(0xFFF2A20C);
  static const Color cream = Color(0xFFFFF3D6);

  static const Color brown = Color(0xFF7A4A21);
  static const Color brownDark = Color(0xFF5A3315);
  static const Color woodLight = Color(0xFFC08A4E);

  static const Color grass = Color(0xFF7DB93B);
  static const Color grassDark = Color(0xFF4E8B2A);

  static const Color ginger = Color(0xFFD9873C);
  static const Color white = Color(0xFFF7F1E6);
  static const Color black = Color(0xFF3A3A3E);
  static const Color pink = Color(0xFFF06EA0);

  static const Color star = Color(0xFFFFD23F);
  static const Color danger = Color(0xFFE23B3B);
}

/// A reusable heavy outlined text look used across the UI to echo the logo.
class OutlinedGameText extends StatelessWidget {
  const OutlinedGameText(
    this.text, {
    super.key,
    this.fontSize = 28,
    this.color = Colors.white,
    this.strokeColor = AppColors.brownDark,
    this.strokeWidth = 5,
    this.letterSpacing = 1.2,
    this.textAlign = TextAlign.center,
    this.height,
  });

  final String text;
  final double fontSize;
  final Color color;
  final Color strokeColor;
  final double strokeWidth;
  final double letterSpacing;
  final TextAlign textAlign;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w900,
      letterSpacing: letterSpacing,
      height: height,
    );
    return Stack(
      children: [
        Text(
          text,
          textAlign: textAlign,
          style: base.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = strokeWidth
              ..strokeJoin = StrokeJoin.round
              ..color = strokeColor,
          ),
        ),
        Text(
          text,
          textAlign: textAlign,
          style: base.copyWith(color: color),
        ),
      ],
    );
  }
}

ThemeData buildAppTheme() {
  return ThemeData(
    useMaterial3: true,
    scaffoldBackgroundColor: AppColors.grass,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.orange,
      primary: AppColors.orange,
      brightness: Brightness.light,
    ),
    fontFamily: 'Roboto',
  );
}
