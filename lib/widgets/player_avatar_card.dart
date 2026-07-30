import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../core/haptics.dart';
import '../core/storage.dart';
import '../core/theme.dart';

/// Player card at the top of the Statistics tab: a portrait the player can
/// shoot with the camera or pick from their library, plus their farm name.
///
/// The picked image is copied into the app's documents directory, because the
/// file the picker hands back lives in a temporary folder the system may clear.
class PlayerAvatarCard extends StatefulWidget {
  const PlayerAvatarCard({super.key});

  @override
  State<PlayerAvatarCard> createState() => _PlayerAvatarCardState();
}

class _PlayerAvatarCardState extends State<PlayerAvatarCard> {
  static const double _size = 92;
  static const int _maxEdge = 720;

  final ImagePicker _picker = ImagePicker();
  String? _portraitPath;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final stored = Storage.instance.playerPortraitPath;
    if (stored != null && File(stored).existsSync()) _portraitPath = stored;
  }

  Future<void> _choosePortrait() async {
    if (_busy) return;
    Haptics.selection();
    final source = await showModalBottomSheet<_PortraitAction>(
      context: context,
      backgroundColor: AppColors.cream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const SizedBox(height: 8),
            _sheetTile(
              sheetContext,
              Icons.photo_camera_rounded,
              'Take a photo',
              _PortraitAction.camera,
            ),
            _sheetTile(
              sheetContext,
              Icons.photo_library_rounded,
              'Choose from library',
              _PortraitAction.library,
            ),
            if (_portraitPath != null)
              _sheetTile(
                sheetContext,
                Icons.delete_outline_rounded,
                'Remove photo',
                _PortraitAction.clear,
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    if (source == _PortraitAction.clear) {
      await Storage.instance.setPlayerPortraitPath(null);
      if (!mounted) return;
      setState(() => _portraitPath = null);
      return;
    }

    setState(() => _busy = true);
    final saved = await _capture(
      source == _PortraitAction.camera
          ? ImageSource.camera
          : ImageSource.gallery,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (saved != null) _portraitPath = saved;
    });
  }

  Widget _sheetTile(
    BuildContext sheetContext,
    IconData icon,
    String label,
    _PortraitAction action,
  ) {
    return ListTile(
      leading: Icon(icon, color: AppColors.orange),
      title: Text(
        label,
        style: const TextStyle(
          color: AppColors.brownDark,
          fontWeight: FontWeight.w800,
        ),
      ),
      onTap: () => Navigator.of(sheetContext).pop(action),
    );
  }

  Future<String?> _capture(ImageSource source) async {
    try {
      final shot = await _picker.pickImage(
        source: source,
        maxWidth: _maxEdge.toDouble(),
        maxHeight: _maxEdge.toDouble(),
        imageQuality: 88,
      );
      if (shot == null) return null;

      final home = await getApplicationDocumentsDirectory();
      final target = File(
        '${home.path}/player_portrait_'
        '${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await target.writeAsBytes(await shot.readAsBytes(), flush: true);

      final previous = Storage.instance.playerPortraitPath;
      await Storage.instance.setPlayerPortraitPath(target.path);
      if (previous != null && previous != target.path) {
        try {
          await File(previous).delete();
        } catch (_) {}
      }
      return target.path;
    } catch (_) {
      // A cancelled or denied pick just leaves the current portrait in place.
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final portrait = _portraitPath;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.brownDark, width: 4),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x55000000),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: _choosePortrait,
            child: Stack(
              alignment: Alignment.bottomRight,
              children: <Widget>[
                Container(
                  width: _size,
                  height: _size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.brown.withValues(alpha: 0.18),
                    border: Border.all(color: AppColors.brownDark, width: 3),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _busy
                      ? const Center(
                          child: SizedBox.square(
                            dimension: 26,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.6,
                              color: AppColors.orange,
                            ),
                          ),
                        )
                      : portrait == null
                          ? const Icon(
                              Icons.person_rounded,
                              size: 46,
                              color: AppColors.brown,
                            )
                          : Image.file(
                              File(portrait),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.person_rounded,
                                size: 46,
                                color: AppColors.brown,
                              ),
                            ),
                ),
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: const BoxDecoration(
                    color: AppColors.orange,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.photo_camera_rounded,
                    size: 15,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const OutlinedGameText(
                  'Farm Keeper',
                  fontSize: 20,
                  color: AppColors.orange,
                  strokeColor: AppColors.brownDark,
                  strokeWidth: 3.5,
                  textAlign: TextAlign.left,
                ),
                const SizedBox(height: 6),
                Text(
                  portrait == null
                      ? 'Add a photo to your player card.'
                      : 'Tap your photo to change it.',
                  style: TextStyle(
                    color: AppColors.brownDark.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

enum _PortraitAction { camera, library, clear }
