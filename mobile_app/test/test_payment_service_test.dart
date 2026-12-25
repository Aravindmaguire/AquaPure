import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:water_purifier_app/data/mock_products.dart';
import 'package:water_purifier_app/models/cart_item_model.dart';
import 'package:water_purifier_app/services/test_payment_service.dart';

import 'fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('razorpay_flutter');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final user = MockAuthService().demoCustomer;
  final cart = [CartItem(product: MockProducts.all.first, quantity: 1)];
  Future<String> checkout(TestPaymentService service) => service.pay(
    user: user,
    items: cart,
    expectedPaise: 2181800,
    address: 'Test address',
    phone: '9876543210',
  );
  const gateway = {
    'keyId': 'rzp_test_fake',
    'amount': 2181800,
    'orderId': 'order_demo',
  };
  const success = {
    'type': 0,
    'data': {
      'razorpay_payment_id': 'pay_unit',
      'razorpay_order_id': 'order_demo',
      'razorpay_signature': 'example',
    },
  };
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  for (final code in [Razorpay.PAYMENT_CANCELLED, Razorpay.NETWORK_ERROR]) {
    test('native failure $code never reaches verification', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => call.method == 'open'
            ? {
                'type': 1,
                'data': {'code': code, 'message': 'test'},
              }
            : null,
      );
      final service = TestPaymentService(
        send: (uid, route, data) async {
          expect(route, 'create-order');
          return gateway;
        },
      );
      await expectLater(
        checkout(service),
        throwsA(
          isA<PaymentProblem>().having(
            (err) => err.message,
            'message',
            contains(
              code == Razorpay.PAYMENT_CANCELLED ? 'cancelled' : 'failed',
            ),
          ),
        ),
      );
      expect(service.awaitingVerification, isFalse);
      expect(cart.single.quantity, 1);
    });
  }
  test(
    'double taps and interrupted verification reuse one SDK checkout',
    () async {
      int opens = 0, creates = 0, verifies = 0;
      String? attempt;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method != 'open') return null;
        opens++;
        expect(call.arguments['order_id'], 'order_demo');
        expect(call.arguments['amount'], 2181800);
        expect(call.arguments['currency'], 'INR');
        return success;
      });
      final service = TestPaymentService(
        send: (uid, route, body) async {
          expect(uid, user.id);
          if (route == 'create-order') {
            creates++;
            attempt = body['attempt'];
            expect(body['items'], [
              {'productId': 'AQ-PUR-001', 'quantity': 1},
            ]);
            return gateway;
          }
          expect(route, 'verify-payment');
          expect(body['attempt'], attempt);
          expect(body['paymentId'], 'pay_unit');
          expect(body['signature'], 'example');
          if (++verifies == 1) throw const PaymentProblem('Awaiting capture');
          return {'status': 'verified', 'id': 'verifiedOrder'};
        },
      );
      final first = expectLater(
        checkout(service),
        throwsA(isA<PaymentProblem>()),
      );
      await expectLater(checkout(service), throwsA(isA<PaymentProblem>()));
      await first;
      expect(service.awaitingVerification, isTrue);
      expect(await checkout(service), 'verifiedOrder');
      expect([creates, opens, verifies], [1, 1, 2]);
    },
  );
  test(
    'reject a live key or a mismatched amount before opening checkout',
    () async {
      for (final response in [
        {...gateway, 'keyId': 'rzp_live_bad'},
        {...gateway, 'amount': 1},
      ]) {
        final service = TestPaymentService(
          send: (uid, route, data) async => response,
          open: (_) async => fail('must not open'),
        );
        await expectLater(checkout(service), throwsA(isA<PaymentProblem>()));
      }
    },
  );
  test('SDK callback alone cannot claim success', () async {
    final service = TestPaymentService(
      send: (uid, route, data) async =>
          route == 'create-order' ? gateway : {'status': 'pending'},
      open: (_) async => {
        'orderId': 'order_demo',
        'paymentId': 'pay_unit',
        'signature': 'bad',
      },
    );
    await expectLater(checkout(service), throwsA(isA<PaymentProblem>()));
  });
}
