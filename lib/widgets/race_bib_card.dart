import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../core/haptics.dart';
import '../core/storage.dart';
import '../core/theme.dart';

/// The player's race bib, shown on the Statistics tab.
///
/// A bib is the numbered card a racer pins on before a start; here the player
/// pins their own photo onto it, shot with the camera or picked from the
/// library. The picked image is copied into the app's documents directory —
/// the file the picker returns lives in a temp folder the system may clear.
class RaceBibCard extends StatefulWidget {
  const RaceBibCard({super.key});

  @override
  State<RaceBibCard> createState() => _RaceBibCardState();
}

class _RaceBibCardState extends State<RaceBibCard> {
  static const double _photoSize = 96;
  static const int _maxEdge = 720;

  final ImagePicker _picker = ImagePicker();
  String? _photoPath;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final stored = Storage.instance.bibPhotoPath;
    if (stored != null && File(stored).existsSync()) _photoPath = stored;
  }

  /// A stable-feeling bib number derived from how far the racer has come, so
  /// the card reads like a real start-list entry instead of a blank frame.
  String get _bibNumber {
    final runs = Storage.instance.gamesPlayed;
    return (7 + runs % 92).toString().padLeft(2, '0');
  }

  Future<void> _editPhoto() async {
    if (_busy) return;
    Haptics.selection();
    final choice = await showModalBottomSheet<_BibChoice>(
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
              'Snap a bib photo',
              _BibChoice.camera,
            ),
            _sheetTile(
              sheetContext,
              Icons.collections_rounded,
              'Pick from library',
              _BibChoice.library,
            ),
            if (_photoPath != null)
              _sheetTile(
                sheetContext,
                Icons.delete_outline_rounded,
                'Clear bib photo',
                _BibChoice.clear,
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;

    if (choice == _BibChoice.clear) {
      await Storage.instance.setBibPhotoPath(null);
      if (!mounted) return;
      setState(() => _photoPath = null);
      return;
    }

    setState(() => _busy = true);
    final saved = await _importFrom(
      choice == _BibChoice.camera ? ImageSource.camera : ImageSource.gallery,
    );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (saved != null) _photoPath = saved;
    });
  }

  Widget _sheetTile(
    BuildContext sheetContext,
    IconData icon,
    String label,
    _BibChoice choice,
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
      onTap: () => Navigator.of(sheetContext).pop(choice),
    );
  }

  Future<String?> _importFrom(ImageSource source) async {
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
        '${home.path}/race_bib_${DateTime.now().millisecondsSinceEpoch}.jpg',
      );
      await target.writeAsBytes(await shot.readAsBytes(), flush: true);

      final previous = Storage.instance.bibPhotoPath;
      await Storage.instance.setBibPhotoPath(target.path);
      if (previous != null && previous != target.path) {
        try {
          await File(previous).delete();
        } catch (_) {}
      }
      return target.path;
    } catch (_) {
      // A cancelled or denied pick just leaves the current photo in place.
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = _photoPath;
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
            onTap: _editPhoto,
            child: Stack(
              alignment: Alignment.bottomRight,
              children: <Widget>[
                Container(
                  width: _photoSize,
                  height: _photoSize,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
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
                      : photo == null
                          ? const Icon(
                              Icons.add_a_photo_rounded,
                              size: 40,
                              color: AppColors.brown,
                            )
                          : Image.file(
                              File(photo),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.add_a_photo_rounded,
                                size: 40,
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
                    Icons.edit_rounded,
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
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    const OutlinedGameText(
                      'Race Bib',
                      fontSize: 20,
                      color: AppColors.orange,
                      strokeColor: AppColors.brownDark,
                      strokeWidth: 3.5,
                      textAlign: TextAlign.left,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '#$_bibNumber',
                      style: const TextStyle(
                        color: AppColors.brownDark,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  photo == null
                      ? 'Pin a photo to your race bib.'
                      : 'Tap the bib to swap your photo.',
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

enum _BibChoice { camera, library, clear }
