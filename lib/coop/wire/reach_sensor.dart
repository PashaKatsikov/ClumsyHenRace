import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Connectivity and reachability checks.
///
/// Resolution targets are third-party anycast hosts, never our own domain — a
/// domain that has not propagated yet (or is blocked by a VPN) would otherwise
/// read as "the device is offline".
class ReachSensor {
  static const List<String> _targets = <String>[
    'captive.apple.com',
    'dns.google',
  ];
  static const Duration _resolveBudget = Duration(milliseconds: 2600);

  final Connectivity _radio = Connectivity();

  Future<bool> hasTransport() async {
    try {
      final links = await _radio.checkConnectivity();
      return links.any((link) => link != ConnectivityResult.none);
    } catch (_) {
      return false;
    }
  }

  /// Resolves both targets at once and accepts the first success. Time-boxed so
  /// a retry tap can never hang.
  Future<bool> reachable() async {
    if (!await hasTransport()) return false;
    final outcomes = await Future.wait(_targets.map(_resolves));
    return outcomes.contains(true);
  }

  Future<bool> _resolves(String host) async {
    try {
      final records = await InternetAddress.lookup(host).timeout(
        _resolveBudget,
      );
      return records.any((record) => record.rawAddress.isNotEmpty);
    } catch (_) {
      return false;
    }
  }

  Stream<List<ConnectivityResult>> get transportChanges =>
      _radio.onConnectivityChanged;
}
