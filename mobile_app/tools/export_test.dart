import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:water_purifier_app/data/mock_products.dart';

void main() {
  test('export exactly 52 unique products for the trusted seed tool', () {
    final rows = MockProducts.all.map((p) => p.toMap()).toList();
    expect(rows.length, 52);
    expect(rows.map((row) => row['id']).toSet().length, 52);
    File('tools/products.json')
        .writeAsStringSync(const JsonEncoder.withIndent('  ').convert(rows));
  });
}
