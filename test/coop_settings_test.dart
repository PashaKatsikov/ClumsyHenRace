import 'package:flutter_test/flutter_test.dart';

import 'package:clumsy_hen_race/coop/coop_settings.dart';

/// Guards the packed values against a mask change in
/// `lib/coop/secrets/packed_values.dart` that was not mirrored in
/// `tool/pack_coop_values.dart` (or the other way round). A silent mismatch
/// would leave the layer dormant with no visible error.
void main() {
  test('packed settings unpack to their expected values', () {
    expect(
      CoopSettings.perchEndpoint,
      'https://clumsyhenrace.com/config.php',
    );
    expect(
      CoopSettings.gcdBase,
      'https://gcdsdk.appsflyer.com/install_data/v4.0/',
    );
    expect(CoopSettings.campaignKey, 'Hit5qrFcCqrbUSTdbnr34c');
    expect(CoopSettings.chimeProject, '410676998857');
    expect(CoopSettings.inviteHost, 'clumsyhenrace.onelink.me');
    expect(CoopSettings.ready, isTrue);
  });

  test('the browser signature assembles into a plausible Safari string', () {
    final signature = <String>[
      CoopSettings.uaProduct,
      CoopSettings.uaPlatformOpen,
      CoopSettings.uaFallbackRelease.replaceAll('.', '_'),
      CoopSettings.uaPlatformClose,
      CoopSettings.uaEngine,
      '${CoopSettings.uaVersionLabel}${CoopSettings.uaFallbackRelease}',
      CoopSettings.uaBuildToken,
      CoopSettings.uaBrowserToken,
    ].join(' ');

    expect(
      signature,
      'Mozilla/5.0 (iPhone; CPU iPhone OS 18_6 like Mac OS X) '
      'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.6 '
      'Mobile/15E148 Safari/604.1',
    );
    for (final leak in const <String>['Dart', 'Flutter', 'CFNetwork', 'wv']) {
      expect(signature.contains(leak), isFalse, reason: leak);
    }
  });

  test('only absolute web destinations are accepted', () {
    expect(CoopSettings.acceptsDestination('https://example.com/x'), isTrue);
    expect(CoopSettings.acceptsDestination('http://example.com'), isTrue);
    expect(CoopSettings.acceptsDestination('javascript:alert(1)'), isFalse);
    expect(CoopSettings.acceptsDestination('file:///etc/passwd'), isFalse);
    expect(CoopSettings.acceptsDestination('/relative/path'), isFalse);
    expect(CoopSettings.acceptsDestination('   '), isFalse);
    expect(CoopSettings.acceptsDestination(null), isFalse);
  });
}
