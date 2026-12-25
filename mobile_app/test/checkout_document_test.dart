import 'package:water_purifier_app/models/delivery_pin.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_purifier_app/data/mock_products.dart';
import 'package:water_purifier_app/models/product_model.dart';
import 'package:water_purifier_app/models/user_model.dart';
import 'package:water_purifier_app/providers/cart_provider.dart';
import 'package:water_purifier_app/providers/order_provider.dart';
import 'package:water_purifier_app/services/firestore_store.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final role in UserRole.values) {
    test(
      'checkout preserves Firestore numeric types for ${role.name}',
      () async {
        final dealer = role == UserRole.dealer;
        final user = dealer
            ? MockAuthService().demoDealer
            : MockAuthService().demoCustomer;
        final cart = CartProvider();
        for (final price in <num>[18490, 18490.0, 18490.75]) {
          final doc = MockProducts.all[cart.distinctItemCount].toMap()
            ..['retailPriceInr'] = price;
          if (dealer) {
            doc['wholesalePriceInr'] = price - 500;
          } else {
            doc.remove('wholesalePriceInr');
          }
          cart.addToCart(Product.fromMap(doc), quantity: 2);
        }
        final order = await OrderProvider(orderService: MockOrderService())
            .placeSimulatedOrder(
              user: user,
              cartItems: cart.items,
              subtotalInr: cart.subtotalInr(role),
              gstInr: cart.gstInr(role),
              shippingInr: cart.shippingFeeInr(role),
              totalInr: cart.grandTotalInr(role),
              dealerSavingsInr: cart.dealerSavingsInr(role),
              deliveryAddress: 'Test address',
              pin: const DeliveryPin(13.08, 80.27),
              paymentMethod: 'Simulated UPI',
            );
        final data = FirestoreOrders.orderDocument(order, 'test-order');
        expect(data['roleAtOrder'], role.name);
        expect(data['userId'], user.id);
        expect(DeliveryPin.read(data)?.label, '13.080000, 80.270000');
        expect(data['id'], 'test-order');
        expect(data['createdAt'], isA<FieldValue>());
        expect(data['status'], 'requested');
        expect(data.containsKey('totalInr'), isFalse);
        final lines = data['items'] as List;
        expect(
          data['productIds'],
          cart.items.map((item) => item.product.id).toList(),
        );
        for (final (index, price) in <num>[18490, 18490.0, 18490.75].indexed) {
          final line = lines[index];
          expect(line['productId'], data['productIds'][index]);
          expect(line['quantity'], isA<int>());
          expect(line['quantity'], 2);
          expect(line['retailPriceInr'].runtimeType, price.runtimeType);
          expect(line['unitPriceInr'].runtimeType, price.runtimeType);
          expect(line['retailPriceInr'], price);
          expect(line['unitPriceInr'], dealer ? price - 500 : price);
        }
        final saved = FirestoreOrders.decodeOrder({
          ...data,
          'createdAt': order.createdAt.toIso8601String(),
        });
        expect(saved.totalInr, cart.grandTotalInr(role));
      },
    );
  }
}
