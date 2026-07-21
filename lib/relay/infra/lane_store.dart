import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/relay_models.dart';

/// Persists the relay routing state: the lane, cached/pending URLs, the push
/// consent flags and the invite cooldown.
class LaneStore {
  static const String _routeKey = 'chr.lane.route';
  static const String _expiryKey = 'chr.lane.expiry';
  static const String _inviteKey = 'chr.lane.invite.after';
  static const String _permissionKey = 'chr.lane.push.allowed';
  static const String _osDeniedKey = 'chr.lane.push.os_denied';
  static const String _savedUrlKey = 'chr.lane.secure.destination';
  static const String _pendingUrlKey = 'chr.lane.secure.pending';

  final FlutterSecureStorage _secure = const FlutterSecureStorage();
  late SharedPreferences _prefs;

  Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
  }

  LaneRoute get route => LaneRoute.parse(_prefs.getString(_routeKey));

  Future<void> saveRoute(LaneRoute route) =>
      _prefs.setString(_routeKey, route.storageValue);

  Future<String?> savedUrl() async {
    try {
      return await _secure.read(key: _savedUrlKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> cacheUrl(String url, int? expiresAt) async {
    try {
      await _secure.write(key: _savedUrlKey, value: url);
      if (expiresAt != null) {
        await _prefs.setInt(_expiryKey, expiresAt);
      }
    } catch (_) {}
  }

  bool get cachedUrlExpired {
    final expiry = _prefs.getInt(_expiryKey);
    return expiry == null ||
        DateTime.now().millisecondsSinceEpoch ~/ 1000 >= expiry;
  }

  Future<void> stashPushUrl(String url) async {
    if (url.trim().isEmpty) return;
    try {
      await _secure.write(key: _pendingUrlKey, value: url.trim());
    } catch (_) {}
  }

  Future<String?> consumePushUrl() async {
    try {
      final value = await _secure.read(key: _pendingUrlKey);
      if (value != null) await _secure.delete(key: _pendingUrlKey);
      return value;
    } catch (_) {
      return null;
    }
  }

  bool get pushAllowed => _prefs.getBool(_permissionKey) ?? false;
  bool get pushDeniedByOs => _prefs.getBool(_osDeniedKey) ?? false;

  Future<void> setPushAllowed(bool value) =>
      _prefs.setBool(_permissionKey, value);

  Future<void> markPushDeniedByOs() => _prefs.setBool(_osDeniedKey, true);

  bool get shouldShowPushInvite {
    if (pushAllowed || pushDeniedByOs) return false;
    final after = _prefs.getInt(_inviteKey);
    return after == null ||
        DateTime.now().millisecondsSinceEpoch ~/ 1000 >= after;
  }

  Future<void> snoozePushInvite(int epochSeconds) =>
      _prefs.setInt(_inviteKey, epochSeconds);
}
