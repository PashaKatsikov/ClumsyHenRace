import 'dart:ui' as ui;
import 'package:flutter/services.dart';

/// Logical asset paths. All art lives directly in `assets/`.
class AssetPaths {
  AssetPaths._();

  static const String bg = 'assets/bg.jpg';
  static const String bgGame = 'assets/bg_game.png';
  static const String bgStats = 'assets/bg_stats.png';
  static const String bgHow = 'assets/bg_how.png';
  static const String logo = 'assets/logo.webp';
  static const String loadingVertical = 'assets/loading_vertical_bg.jpg';
  static const String loadingHorizontal = 'assets/loading_horizontal_bg.jpg';

  static const String henGinger = 'assets/feather_ginger.webp';
  static const String henWhite = 'assets/feather_white.webp';
  static const String henBlack = 'assets/feather_black.webp';
  static const String henPink = 'assets/feather_pink.webp';

  static const String feederGinger = 'assets/feeder_ginger.webp';
  static const String feederWhite = 'assets/feeder_white.webp';
  static const String feederBlack = 'assets/feeder_black.webp';
  static const String feederPink = 'assets/feeder_pink.webp';

  static const String pathStraight = 'assets/dirt_path_tile.webp';
  static const String pathCorner = 'assets/path_corner_tile.webp';
}

/// Decoded [ui.Image] handles used by the [CustomPainter] game renderer.
/// Loaded once during the loading screen and kept for the whole session.
class GameImages {
  GameImages._(this._images);

  final Map<String, ui.Image> _images;

  ui.Image get bg => _images[AssetPaths.bg]!;
  ui.Image get logo => _images[AssetPaths.logo]!;

  ui.Image get henGinger => _images[AssetPaths.henGinger]!;
  ui.Image get henWhite => _images[AssetPaths.henWhite]!;
  ui.Image get henBlack => _images[AssetPaths.henBlack]!;
  ui.Image get henPink => _images[AssetPaths.henPink]!;

  ui.Image get feederGinger => _images[AssetPaths.feederGinger]!;
  ui.Image get feederWhite => _images[AssetPaths.feederWhite]!;
  ui.Image get feederBlack => _images[AssetPaths.feederBlack]!;
  ui.Image get feederPink => _images[AssetPaths.feederPink]!;

  ui.Image get pathStraight => _images[AssetPaths.pathStraight]!;
  ui.Image get pathCorner => _images[AssetPaths.pathCorner]!;

  static GameImages? _instance;
  static GameImages get instance => _instance!;
  static bool get isReady => _instance != null;

  static const List<String> _all = [
    AssetPaths.bg,
    AssetPaths.logo,
    AssetPaths.henGinger,
    AssetPaths.henWhite,
    AssetPaths.henBlack,
    AssetPaths.henPink,
    AssetPaths.feederGinger,
    AssetPaths.feederWhite,
    AssetPaths.feederBlack,
    AssetPaths.feederPink,
    AssetPaths.pathStraight,
    AssetPaths.pathCorner,
  ];

  /// Decodes every gameplay image. [onProgress] reports 0..1 completion so the
  /// loading bar reflects real work.
  static Future<void> preload({void Function(double progress)? onProgress}) async {
    if (_instance != null) {
      onProgress?.call(1);
      return;
    }
    final map = <String, ui.Image>{};
    var done = 0;
    for (final path in _all) {
      map[path] = await _decode(path);
      done++;
      onProgress?.call(done / _all.length);
    }
    _instance = GameImages._(map);
  }

  static Future<ui.Image> _decode(String path) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }
}
