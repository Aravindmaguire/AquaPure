import 'confirmation_service.dart';
import '../models/delivery_pin.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../models/cart_item_model.dart';
import '../models/user_model.dart';

typedef Payload = Map<String, dynamic>;
typedef SendPaymentRequest = Future<Payload> Function(
  String uid,
  String route,
  Payload body,
);

class PaymentProblem implements Exception {
  const PaymentProblem(this.message);
  final String message;
}

const paymentOrigin = String.fromEnvironment('PAYMENT_API_ORIGIN');
bool get paymentsConfigured {
  final url = Uri.tryParse(paymentOrigin);
  return url != null &&
      url.scheme == 'https' &&
      url.host.isNotEmpty &&
      url.userInfo.isEmpty &&
      !url.hasQuery &&
      !url.hasFragment &&
      (url.path.isEmpty || url.path == '/');
}

Future<Payload> _post(String uid, String route, Payload data) async {
  if (!paymentsConfigured) {
    throw const PaymentProblem(
      'Razorpay test mode is not configured in this build.',
    );
  }
  final user = FirebaseAuth.instance.currentUser;
  if (user == null || user.uid != uid) {
    throw const PaymentProblem('Sign in again to continue.');
  }
  final token = await user.getIdToken();
  if (token == null) throw const PaymentProblem('Sign in again to continue.');
  final request =
      http.Request('POST', Uri.parse(paymentOrigin).resolve('/api/$route'))
        ..followRedirects = false
        ..headers.addAll({
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        })
        ..body = jsonEncode(data);
  final client = http.Client();
  try {
    final response = await client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 25));
    final body = jsonDecode(response.body) as Payload;
    if (response.statusCode != 200) {
      throw PaymentProblem(switch (body['error']) {
        'price_changed' || 'stock_changed' || 'cart_changed' =>
          'Prices or stock changed. Refresh the catalog and rebuild your cart.',
        'sign_in_required' => 'Sign in again to continue.',
        'creation_pending' => 'Order creation is pending. Try again shortly.',
        'already_verified' =>
          'This payment was already verified. Check Order History.',
        'not_configured' =>
          'Razorpay test credentials are not configured on the server.',
        'not_captured' =>
          'Capture is pending. Retry verification without paying again.',
        _ =>
          route == 'verify-payment'
              ? 'Payment not verified. Retry verification or check Order History.'
              : 'Unable to start test checkout. Please try again.',
      });
    }
    return body;
  } finally {
    client.close();
  }
}

Future<Payload> _openCheckout(Payload options) async {
  final sdk = Razorpay();
  final result = Completer<Payload>();
  void fail(String message) {
    if (!result.isCompleted) result.completeError(PaymentProblem(message));
  }

  // The plugin exposes an async void open method. Route platform errors to the same future.
  runZonedGuarded(() {
    sdk.on(Razorpay.EVENT_PAYMENT_SUCCESS, (PaymentSuccessResponse r) {
      if (!result.isCompleted) {
        result.complete({
          'paymentId': r.paymentId,
          'orderId': r.orderId,
          'signature': r.signature,
        });
      }
    });
    sdk.on(Razorpay.EVENT_PAYMENT_ERROR, (PaymentFailureResponse r) {
      fail(
        r.code == Razorpay.PAYMENT_CANCELLED
            ? 'Test payment cancelled. Your cart is unchanged.'
            : 'Test payment failed. Your cart is unchanged.',
      );
    });
    sdk.on(
      Razorpay.EVENT_EXTERNAL_WALLET,
      (ExternalWalletResponse r) =>
          fail('External wallet payment has not been verified.'),
    );
    sdk.open(options);
  }, (_, _) => fail('Could not open Razorpay. Please try again.'));
  try {
    return await result.future;
  } finally {
    sdk.clear();
  }
}

/// One checkout attempt per unchanged cart. Keep the signed callback in memory
/// across network failures so retries only call the verification endpoint.
class TestPaymentService {
  TestPaymentService({this.send = _post, this.open = _openCheckout});
  final SendPaymentRequest send;
  final Future<Payload> Function(Payload) open;
  String? _cartKey;
  String? _owner;
  bool matchesCart = true;
  String? _attempt;
  Payload? _proof;
  bool _busy = false;
  bool get awaitingVerification => _proof != null;

  Future<String> pay({
    required UserModel user,
    required List<CartItem> items,
    required int expectedPaise,
    required String address,
    DeliveryPin? pin,
    required String phone,
  }) async {
    if (_busy) throw const PaymentProblem('Payment is already in progress.');
    _busy = true;
    try {
      final lines = items
          .map((i) => {'productId': i.product.id, 'quantity': i.quantity})
          .toList();
      final cartKey = jsonEncode([
        user.id,
        lines,
        address.trim(),
        if (pin != null) pin.fields,
        expectedPaise,
        user.role.name,
      ]);
      if (_proof != null && user.id != _owner) {
        throw const PaymentProblem('Sign in again to continue.');
      }
      if (_cartKey != cartKey && _proof == null) {
        _owner = user.id;
        _cartKey = cartKey;
        final random = Random.secure();
        _attempt = List.generate(
          16,
          (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
        ).join();
      }
      if (_proof == null) {
        final gateway = await send(user.id, 'create-order', {
          'attempt': _attempt,
          'items': lines,
          'deliveryAddress': address.trim(),
          ...?pin?.fields,
          'expectedPaise': expectedPaise,
        });
        if (gateway['amount'] != expectedPaise ||
            gateway['keyId'] is! String ||
            !(gateway['keyId'] as String).startsWith('rzp_test_') ||
            gateway['orderId'] is! String) {
          throw const PaymentProblem(
            'Invalid test order. No payment was started.',
          );
        }
        final callback = await open({
          'key': gateway['keyId'],
          'order_id': gateway['orderId'],
          'currency': 'INR',
          'amount': expectedPaise,
          'name': 'AquaPure',
          'description': 'Test payment',
          'prefill': {'email': user.email, 'contact': phone.trim()},
        });
        if (callback['orderId'] != gateway['orderId'] ||
            callback['paymentId'] == null ||
            callback['signature'] == null) {
          throw const PaymentProblem(
            'Incomplete payment response. Check Order History before retrying.',
          );
        }
        _proof = {'attempt': _attempt, ...callback};
      }
      matchesCart = _cartKey == cartKey;
      final verified = await send(user.id, 'verify-payment', _proof!);
      if (verified['status'] != 'verified' || verified['id'] is! String) {
        throw const PaymentProblem('Payment has not been verified.');
      }
      final id = verified['id'] as String;
      unawaited(Confirmations.send(user.id, 'orders', id));
      return id;
    } finally {
      _busy = false;
    }
  }
}
