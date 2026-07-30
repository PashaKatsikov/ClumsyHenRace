import 'dart:convert';

import '../coop_settings.dart';
import '../model/trail.dart';
import '../model/whisper.dart';
import 'coop_vault.dart';
import 'roost_identity.dart';

/// Talks to the perch (config) endpoint: posts the flat attribution payload and
/// remembers a granted destination for later launches.
class PerchClient {
  PerchClient(this._identity, this._vault);

  final RoostIdentity _identity;
  final CoopVault _vault;

  static const Map<String, String> _wireHeaders = <String, String>{
    'Accept': 'application/json',
    'Content-Type': 'application/json',
  };

  Future<PerchReply> ask(Map<String, dynamic> payload) async {
    if (!CoopSettings.ready) {
      return PerchReply.declined('settings_incomplete');
    }
    try {
      whisper(() => 'coop:perch → ${jsonEncode(payload)}');
      final answer = await _identity
          .post(
            Uri.parse(CoopSettings.perchEndpoint),
            headers: _wireHeaders,
            body: jsonEncode(payload),
          )
          .timeout(CoopSettings.perchTimeout);

      whisper(() => 'coop:perch ← ${answer.statusCode} ${answer.body}');
      if (answer.statusCode != 200) {
        return PerchReply.declined('status_${answer.statusCode}');
      }

      final decoded = jsonDecode(answer.body);
      if (decoded is! Map) return PerchReply.declined('unreadable_body');

      final reply = PerchReply.fromWire(Map<String, dynamic>.from(decoded));
      if (reply.grantsDestination) {
        await _vault.rememberDestination(reply.destination!, reply.expiresAt);
      }
      return reply;
    } catch (error) {
      whisper(() => 'coop:perch ✕ $error');
      return PerchReply.declined('transport_failure');
    }
  }
}
