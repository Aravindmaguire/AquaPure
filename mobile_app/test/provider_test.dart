import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:water_purifier_app/data/mock_products.dart';
import 'package:water_purifier_app/models/product_model.dart';
import 'package:water_purifier_app/models/service_booking_model.dart';
import 'package:water_purifier_app/models/user_model.dart';
import 'package:water_purifier_app/providers/auth_provider.dart';
import 'package:water_purifier_app/providers/cart_provider.dart';
import 'package:water_purifier_app/providers/catalog_provider.dart';
import 'package:water_purifier_app/providers/order_provider.dart';
import 'package:water_purifier_app/providers/service_booking_provider.dart';
import 'package:water_purifier_app/providers/theme_provider.dart';
import 'package:water_purifier_app/utils/formatters.dart';

import 'fixtures.dart';

import 'package:water_purifier_app/services/firestore_store.dart';

void main() {
  test('only approved dealer profiles get wholesale pricing', () {
    for (final status in ['none', 'pending', 'revoked', 'approved']) {
      final user = UserModel.fromMap({
        'role': 'dealer',
        'isSimulated': false,
        'dealerStatus': status,
      });
      expect(user.isDealer, status == 'approved');
    }
    expect(UserModel.fromMap({'role': 'admin'}).isDealer, isFalse);
  });
  test('order history recomputes amounts from approved price snapshots', () {
    final order = FirestoreOrders.decodeOrder({
      'roleAtOrder': 'dealer',
      'totalInr': 1,
      'items': [
        {'unitPriceInr': 1000, 'retailPriceInr': 1500, 'quantity': 3},
      ],
    });
    expect(order.totalInr, 3689);
    expect(order.dealerSavingsInr, 1500);
  });
  test(
    'orders and visits survive reopening only for their own demo user',
    () async {
      final directory = await Directory.systemTemp.createTemp('aquapure_test');
      addTearDown(() => directory.delete(recursive: true));
      const customer = 'USR-CUST-101';
      const dealer = 'USR-DLR-204';
      final orders = MockOrderService(directory);
      final visits = MockServiceBookingService(directory);
      final order = (await orders.fetchOrders(customer)).single;
      final visit = (await visits.fetchBookings(customer)).single;
      await orders.placeOrder(order);
      await visits.createBooking(visit);
      final saved = await MockOrderService(directory).fetchOrders(customer);
      expect(saved, hasLength(2));
      expect(saved.first.toMap(), order.toMap());
      final restored = await MockServiceBookingService(directory)
          .fetchBookings(customer);
      expect(restored, hasLength(2));
      expect(restored.first.toMap(), visit.toMap());
      expect((await orders.fetchOrders(dealer)).single.userId, dealer);
      expect(await visits.fetchBookings(dealer), isEmpty);
      expect(await orders.fetchOrders('new'), isEmpty);
    },
  );
  group('MockProducts catalog validation', () {
    test('contains at least 50 unique products across all 5 categories', () {
      expect(MockProducts.all.length, greaterThanOrEqualTo(50));

      final ids = MockProducts.all.map((p) => p.id).toSet();
      expect(ids.length, MockProducts.all.length);

      for (final category in ProductCategory.values) {
        final count = MockProducts.all
            .where((p) => p.category == category)
            .length;
        expect(count, greaterThanOrEqualTo(10), reason: category.label);
      }

      for (final product in MockProducts.all) {
        expect(product.retailPriceInr, greaterThan(0));
        expect(product.wholesalePriceInr, greaterThan(0));
        expect(product.wholesalePriceInr, lessThan(product.retailPriceInr));
        expect(product.stockQuantity, greaterThan(0));
        expect(
          File(product.imagePath).existsSync(),
          isTrue,
          reason: product.id,
        );
        expect(product.description.trim(), isNotEmpty);
      }
    });
  });

  group('AppFormatters', () {
    test('formats INR with Indian grouping', () {
      expect(AppFormatters.formatInr(499), '₹499');
      expect(AppFormatters.formatInr(18490), '₹18,490');
      expect(AppFormatters.formatInr(124990), '₹1,24,990');
    });
  });

  group('CatalogProvider & CartProvider', () {
    test('filters by category and search query', () {
      final catalog = CatalogProvider(
        catalogService: TestCatalog(),
        initial: MockProducts.all,
      );
      catalog.selectCategory(ProductCategory.waterPumps);
      final pumps = catalog.filteredProducts(UserRole.customer);
      expect(pumps, isNotEmpty);
      expect(
        pumps.every((p) => p.category == ProductCategory.waterPumps),
        isTrue,
      );

      catalog.setSearchQuery('Multistage');
      final multistage = catalog.filteredProducts(UserRole.customer);
      expect(multistage, isNotEmpty);
      expect(
        multistage.every(
          (p) =>
              p.name.contains('VertiFlow') ||
              p.description.toLowerCase().contains('multistage'),
        ),
        isTrue,
      );
    });

    test('computes customer retail vs dealer wholesale totals accurately', () {
      final cart = CartProvider();
      final purifier = MockProducts.all.first; // 18490 retail, 13200 wholesale

      cart.addToCart(purifier, quantity: 2);
      expect(cart.totalUnitCount, 2);
      expect(cart.subtotalInr(UserRole.customer), 36980);
      expect(cart.subtotalInr(UserRole.dealer), 26400);
      expect(cart.dealerSavingsInr(UserRole.dealer), 10580);
      expect(cart.shippingFeeInr(UserRole.customer), 0);
      expect(cart.shippingFeeInr(UserRole.dealer), 0);
      expect(cart.gstInr(UserRole.customer), (36980 * 0.18).roundToDouble());

      cart.incrementQuantity(purifier.id, step: 3);
      expect(cart.quantityOf(purifier.id), 5);

      cart.decrementQuantity(purifier.id, step: 2);
      expect(cart.quantityOf(purifier.id), 3);

      cart.removeFromCart(purifier.id);
      expect(cart.isEmpty, isTrue);
    });
  });

  group('Auth, Order, Service & Theme providers', () {
    test(
      'simulates login, registration, order placement, and service booking',
      () async {
        final auth = AuthProvider(authService: MockAuthService());
        final ok = await auth.signIn(
          email: 'dealer@aquapure.in',
          password: 'password123',
        );
        expect(ok, isTrue);
        expect(auth.isDealer, isTrue);

        final regOk = await auth.register(
          name: 'Meera Nair',
          email: 'meera@example.in',
          phone: '9876543211',
          password: 'password123',
          role: UserRole.dealer,
          address: 'MG Road',
          city: 'Kochi',
          businessName: 'Kerala Aqua Tech',
          gstNumber: '32AABCK1234L1Z5',
        );
        expect(regOk, isTrue);
        expect(auth.currentUser?.businessName, 'Kerala Aqua Tech');

        final cart = CartProvider();
        final pump = MockProducts.all.firstWhere(
          (p) => p.category == ProductCategory.waterPumps,
        );
        cart.addToCart(pump, quantity: 10);

        final orderProvider = OrderProvider(orderService: MockOrderService());
        final user = auth.currentUser!;
        final placed = await orderProvider.placeSimulatedOrder(
          user: user,
          cartItems: cart.items,
          subtotalInr: cart.subtotalInr(user.role),
          gstInr: cart.gstInr(user.role),
          shippingInr: cart.shippingFeeInr(user.role),
          totalInr: cart.grandTotalInr(user.role),
          dealerSavingsInr: cart.dealerSavingsInr(user.role),
          deliveryAddress: '${user.address}, ${user.city}',
          paymentMethod: 'Dealer Net-30 Credit (Simulated)',
        );
        expect(placed.isSimulated, isTrue);
        expect(orderProvider.orders.first.id, placed.id);

        final serviceProvider = ServiceBookingProvider(
          service: MockServiceBookingService(),
        );
        final booking = await serviceProvider.createBooking(
          userId: user.id,
          serviceType: ServiceType.installation,
          productModel: 'AquaPure Aura Pro 12L RO+UV+UF',
          preferredDate: DateTime(2026, 12, 30),
          timeSlot: '10:00 AM - 12:00 PM',
          address: 'MG Road, Kochi',
          phone: '9876543211',
        );
        expect(serviceProvider.bookings.first.id, booking.id);

        final theme = ThemeProvider();
        expect(theme.isDarkMode, isFalse);
        theme.toggleTheme();
        expect(theme.isDarkMode, isTrue);
      },
    );
  });
}
