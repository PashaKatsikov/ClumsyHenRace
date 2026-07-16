import 'package:flutter/material.dart';

import '../core/game_assets.dart';

/// The shared farm background used behind every menu/tab screen: the painted
/// farm photo with a soft dark scrim on top for text legibility.
class AppBackground extends StatelessWidget {
  const AppBackground({
    super.key,
    required this.child,
    this.scrim = 0.28,
    this.asset = AssetPaths.bg,
  });

  final Widget child;
  final double scrim;

  /// Which farm background image to show. Defaults to the shared menu/loading
  /// scene; individual tabs pass their own for variety.
  final String asset;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(asset, fit: BoxFit.cover),
        Container(color: Colors.black.withValues(alpha: scrim)),
        child,
      ],
    );
  }
}
