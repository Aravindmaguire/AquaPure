import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:water_purifier_app/main.dart';
import 'package:water_purifier_app/screens/login_screen.dart';

import 'package:water_purifier_app/data/mock_products.dart';
import 'package:water_purifier_app/providers/auth_provider.dart';
import 'package:water_purifier_app/providers/catalog_provider.dart';

import 'fixtures.dart';

import 'package:water_purifier_app/providers/order_provider.dart';
import 'package:water_purifier_app/providers/service_booking_provider.dart';

Future<void> login(WidgetTester tester, String role) async {
  await tester.enterText(find.byType(TextFormField).first, '$role@aquapure.in');
  await tester.enterText(find.byType(TextFormField).last, 'password123');
  await tester.ensureVisible(find.text('Sign In'));
  await tester.tap(find.text('Sign In'));
}

void main() {
  testWidgets('compact phone can browse dealer catalog and open details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(720, 1440);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      AquaPureApp(
        home: const LoginScreen(),
        auth: AuthProvider(authService: MockAuthService()),
        orders: OrderProvider(orderService: MockOrderService()),
        bookings: ServiceBookingProvider(service: MockServiceBookingService()),
        catalog: CatalogProvider(
          catalogService: TestCatalog(),
          initial: MockProducts.all,
        ),
      ),
    );

    await login(tester, 'dealer');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Catalog'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Aura Pro').first);
    await tester.pumpAndSettle();
    expect(find.byType(BackButton), findsOneWidget);
  });
  testWidgets(
    'AquaPure end-to-end login, catalog, cart, checkout, services & dark mode flow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        AquaPureApp(
          home: const LoginScreen(),
          auth: AuthProvider(authService: MockAuthService()),
          orders: OrderProvider(orderService: MockOrderService()),
          bookings: ServiceBookingProvider(
            service: MockServiceBookingService(),
          ),
          catalog: CatalogProvider(
            catalogService: TestCatalog(),
            initial: MockProducts.all,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Welcome back'), findsOneWidget);
      await login(tester, 'customer');
      await tester.pumpAndSettle();

      // Bottom navigation tabs should be visible.
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Catalog'), findsOneWidget);
      expect(find.text('Cart'), findsOneWidget);
      expect(find.text('Services'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);

      // Switch to Catalog tab.
      await tester.tap(find.text('Catalog'));
      await tester.pumpAndSettle();

      expect(find.text('Product Catalog'), findsOneWidget);
      expect(find.text('52 products'), findsOneWidget);

      // Add first product to cart directly from catalog card.
      final addButton = find.text('Add to Cart').first;
      await tester.ensureVisible(addButton);
      await tester.tap(addButton);
      await tester.pumpAndSettle();

      // Tap VIEW CART on SnackBar (or switch tab cleanly once snackbar settles).
      await tester.tap(find.text('VIEW CART'));
      await tester.pumpAndSettle();
      expect(find.text('Proceed to Checkout'), findsOneWidget);

      // Navigate to Simulated Checkout and place simulated order.
      await tester.tap(find.text('Proceed to Checkout'));
      await tester.pumpAndSettle();
      expect(find.text('Simulated Checkout'), findsOneWidget);

      await tester.tap(
        find.widgetWithText(ElevatedButton, 'Place Simulated Order • ₹21,818'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Simulated Order Placed!'), findsOneWidget);
      await tester.tap(find.text('View Orders'));
      await tester.pumpAndSettle();

      expect(find.text('Order History'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Open Services tab and verify booking form.
      await tester.tap(find.text('Services'));
      await tester.pumpAndSettle();
      expect(find.text('RO Service & AMC'), findsOneWidget);

      // Open Profile tab and toggle Dark Mode.
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Dark Mode'), findsOneWidget);
      await tester.tap(find.text('Dark Mode'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Sign Out'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.text('Demo Dealer'), findsNothing);
    },
  );

  testWidgets('Dealer role pricing, bulk quantity, and service booking flow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      AquaPureApp(
        home: const LoginScreen(),
        auth: AuthProvider(authService: MockAuthService()),
        orders: OrderProvider(orderService: MockOrderService()),
        bookings: ServiceBookingProvider(service: MockServiceBookingService()),
        catalog: CatalogProvider(
          catalogService: TestCatalog(),
          initial: MockProducts.all,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Sign in as Demo Dealer.
    await login(tester, 'dealer');
    await tester.pumpAndSettle();

    expect(find.text('Dealer Wholesale'), findsOneWidget);

    // Navigate to Catalog and verify wholesale pricing & bulk add button.
    await tester.tap(find.text('Catalog'));
    await tester.pumpAndSettle();
    expect(find.text('Dealer Wholesale'), findsOneWidget);

    final bulkAddButton = find.textContaining('Add Bulk').first;
    await tester.ensureVisible(bulkAddButton);
    await tester.tap(bulkAddButton);
    await tester.pumpAndSettle();

    // Open Cart via snackbar action and verify Dealer bulk savings banner + +5 chip.
    await tester.tap(find.text('VIEW CART'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Dealer Bulk Pricing Active'), findsOneWidget);
    expect(find.text('+5'), findsOneWidget);

    // Increment by +5 using dealer bulk quick-add chip.
    await tester.tap(find.text('+5'));
    await tester.pumpAndSettle();
    expect(find.text('Cart (8 units)'), findsOneWidget);

    // Open Services tab and submit a booking.
    await tester.tap(find.text('Services'));
    await tester.pumpAndSettle();
    final bookBtn = find.text('Book Technician Visit');
    await tester.scrollUntilVisible(
      bookBtn,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(bookBtn);
    await tester.pumpAndSettle();
    expect(find.text('My Bookings (1)'), findsOneWidget);
  });
}
