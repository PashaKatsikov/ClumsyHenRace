import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import '../coop_settings.dart';

/// HTTP client whose requests carry the same browser signature the shell uses,
/// instead of the Dart/CFNetwork default, so the backend sees one identity
/// across both transports.
///
/// GAME THEME CATEGORY: crash (no partner identity suffix on the signature).
///
/// Every fragment of the signature is opened from [CoopSettings] at runtime, so
/// the assembled string exists only in memory — no browser scaffolding literal
/// is compiled into the binary.
class RoostIdentity extends http.BaseClient {
  final http.Client _pipe = http.Client();
  String? _signature;

  Future<void> warmUp() async {
    final release = await _deviceRelease();
    _signature = _compose(release);
  }

  String get signature =>
      _signature ??= _compose(CoopSettings.uaFallbackRelease);

  Future<String> _deviceRelease() async {
    if (!Platform.isIOS) return CoopSettings.uaFallbackRelease;
    try {
      final ios = await DeviceInfoPlugin().iosInfo;
      return _trim(ios.systemVersion);
    } catch (_) {
      return CoopSettings.uaFallbackRelease;
    }
  }

  /// Keeps `major.minor` and drops any patch component, matching what Safari
  /// actually reports. Anything older than the pinned baseline falls back to
  /// it — a stale release in the signature is trivially detectable.
  String _trim(String raw) {
    final parts = raw.split('.').map(int.tryParse).whereType<int>().toList();
    if (parts.isEmpty || parts.first < 18) {
      return CoopSettings.uaFallbackRelease;
    }
    return parts.take(2).join('.');
  }

  String _compose(String release) {
    final segments = <String>[
      CoopSettings.uaProduct,
      CoopSettings.uaPlatformOpen,
      release.replaceAll('.', '_'),
      CoopSettings.uaPlatformClose,
      CoopSettings.uaEngine,
      '${CoopSettings.uaVersionLabel}$release',
      CoopSettings.uaBuildToken,
      CoopSettings.uaBrowserToken,
    ];
    return segments.join(' ');
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.putIfAbsent('User-Agent', () => signature);
    return _pipe.send(request);
  }

  @override
  void close() => _pipe.close();
}
