import 'package:flutter_test/flutter_test.dart';
import 'package:offgrid_share/strings.dart';

void main() {
  test('every error code has its own message in both languages', () {
    const codes = [
      'identity_mismatch', 'busy', 'rejected', 'cancelled', 'hash', 'io', 'protocol', 'timeout',
      'connection_lost', 'hotspot_failed', 'join_failed', 'location_off', 'permission_denied',
      'pairing_failed', 'wifi_off',
    ];
    for (final lang in AppLang.values) {
      S.lang = lang;
      final fallback = S.error('unknown-code');
      for (final c in codes) {
        expect(S.error(c), isNot(fallback), reason: '$lang $c');
      }
    }
    S.lang = AppLang.en;
    expect(S.error('connection_lost'), 'Connection lost');
    S.lang = AppLang.tr;
    expect(S.error('busy'), contains('meşgul'));
  });
}
