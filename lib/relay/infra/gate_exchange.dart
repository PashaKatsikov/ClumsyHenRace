import 'dart:convert';

import '../config/relay_config.dart';
import '../core/relay_log.dart';
import '../core/relay_models.dart';
import 'lane_store.dart';
import 'masked_agent.dart';

/// POSTs the flat attribution payload to the config endpoint and caches a
/// granted destination URL for returning launches.
class GateExchange {
  GateExchange(this._agent, this._store);

  final MaskedAgent _agent;
  final LaneStore _store;

  Future<GateReply> request(Map<String, dynamic> payload) async {
    if (!RelayConfig.relayCredentialsReady) {
      return GateReply.rejected('credentials_unavailable');
    }
    try {
      relayTrace(() => '[CHR.GATE] request ${jsonEncode(payload)}');
      final response = await _agent
          .post(
            Uri.parse(RelayConfig.endpoint),
            headers: const <String, String>{
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 15));
      relayTrace(
        () => '[CHR.GATE] response ${response.statusCode} ${response.body}',
      );
      if (response.statusCode != 200) {
        return GateReply.rejected('http_${response.statusCode}');
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return GateReply.rejected('invalid_response');
      final reply = GateReply.fromJson(Map<String, dynamic>.from(decoded));
      if (reply.hasDestination) {
        await _store.cacheUrl(reply.url!, reply.expiresAt);
      }
      return reply;
    } catch (error) {
      relayTrace(() => '[CHR.GATE] failed: $error');
      return GateReply.rejected('network_failure');
    }
  }
}
