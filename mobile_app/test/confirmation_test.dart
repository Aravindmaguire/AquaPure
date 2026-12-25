import 'package:flutter_test/flutter_test.dart';
import 'package:water_purifier_app/services/confirmation_service.dart';

void main() {
  test('Confirmation requests require a configured HTTPS origin', () {
    for (final value in [
      '',
      'http://example.org',
      'https://a@example.org',
      'https://example.org/api',
      'https://example.org?x=2',
    ]) {
      expect(Confirmations.endpoint(value), isNull);
    }
    expect(
      Confirmations.endpoint('https://example.org/').toString(),
      'https://example.org/api/confirmations',
    );
  });
}
