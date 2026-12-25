import '../models/delivery_pin.dart';

import 'dart:async';

import '../services/firestore_store.dart';
import '../services/test_payment_service.dart';

import 'package:flutter/foundation.dart';

import '../models/cart_item_model.dart';
import '../models/order_model.dart';
import '../models/user_model.dart';
import '../services/order_service.dart';

/// Manages account order history and simulated order placement.
class OrderProvider extends ChangeNotifier {
  OrderProvider({required this.orderService});

  final OrderService orderService;
  TestPaymentService testPayment = TestPaymentService();
  List<OrderModel> _orders = [];
  bool _isPlacingOrder = false;

  List<OrderModel> get orders => List.unmodifiable(_orders);
  bool get isPlacingOrder => _isPlacingOrder;

  StreamSubscription<List<OrderModel>>? _sub;
  String? _uid;
  bool syncFailed = false;
  void reset() {
    testPayment = TestPaymentService();
    _uid = null;
    _sub?.cancel();
    _sub = null;
    _orders = [];
    syncFailed = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> loadOrders(String userId) async {
    if (_uid == userId && _sub != null && !syncFailed) return;
    reset();
    _uid = userId;
    final service = orderService;
    if (service is FirestoreOrders) {
      _sub = service
          .watch(userId)
          .listen(
            (value) {
              if (_uid != userId) return;
              _orders = value;
              syncFailed = false;
              notifyListeners();
            },
            onError: (Object error) {
              if (_uid == userId) {
                syncFailed = true;
                notifyListeners();
              }
            },
          );
    } else {
      _orders = await service.fetchOrders(userId);
      notifyListeners();
    }
  }

  Future<OrderModel> placeSimulatedOrder({
    required UserModel user,
    required List<CartItem> cartItems,
    required double subtotalInr,
    required double gstInr,
    required double shippingInr,
    required double totalInr,
    required double dealerSavingsInr,
    required String deliveryAddress,
    DeliveryPin? pin,
    required String paymentMethod,
  }) async {
    _isPlacingOrder = true;
    notifyListeners();
    try {
      final lineItems = cartItems
          .map(
            (cartItem) => OrderLineItem(
              productId: cartItem.product.id,
              productName: cartItem.product.name,
              imagePath: cartItem.product.imagePath,
              quantity: cartItem.quantity,
              retailPriceInr: cartItem.product.retailPriceInr,
              unitPriceInr: cartItem.unitPrice(user.role),
            ),
          )
          .toList();

      final order = OrderModel(
        id: 'AQP-${DateTime.now().year}-${1000 + (DateTime.now().millisecondsSinceEpoch % 9000)}',
        userId: user.id,
        roleAtOrder: user.role,
        items: lineItems,
        subtotalInr: subtotalInr,
        gstInr: gstInr,
        shippingInr: shippingInr,
        totalInr: totalInr,
        dealerSavingsInr: dealerSavingsInr,
        deliveryAddress: deliveryAddress.trim(),
        pin: pin,
        paymentMethod: paymentMethod,
        status: OrderStatus.confirmed,
        createdAt: DateTime.now(),
        isSimulated: true,
      );

      final saved = await orderService.placeOrder(order);
      if (orderService is! FirestoreOrders) await loadOrders(user.id);
      return saved;
    } finally {
      _isPlacingOrder = false;
      notifyListeners();
    }
  }
}
