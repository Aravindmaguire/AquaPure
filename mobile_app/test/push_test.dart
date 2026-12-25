import 'package:flutter_test/flutter_test.dart';
import 'package:water_purifier_app/services/push_service.dart';

void main() {
  test('Foreground and background push guard rejects stale, signed out and other sessions', () {
    final session = 'a' * 64;
    final stored = 'owner:$session';
    expect(matchesPush('owner', stored, session), isTrue);
    expect(matchesPush('other', stored, session), isFalse);
    expect(matchesPush(null, stored, session), isFalse);
    expect(matchesPush('owner', null, session), isFalse);
    expect(matchesPush('owner', stored, 'b' * 64), isFalse);
    expect(matchesPush('owner', 'owner:', ''), isFalse);
  });
}
