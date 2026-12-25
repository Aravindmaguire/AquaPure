import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:water_purifier_app/models/delivery_pin.dart';
import 'package:water_purifier_app/screens/delivery_map.dart';

void main() {
  testWidgets('Map requires selection and returns the moved pin', (
    tester,
  ) async {
    DeliveryPin? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await Navigator.push<DeliveryPin>(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const DeliveryMap(baseLayer: SizedBox.expand()),
                  ),
                );
              },
              child: const Text('Map'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Map'));
    await tester.pumpAndSettle();
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.drag(find.byType(FlutterMap), const Offset(-100, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use this pin'));
    await tester.pumpAndSettle();
    expect(result!.longitude, greaterThan(78.96));
  });
}
