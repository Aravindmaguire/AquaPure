import 'confirmation_service.dart';

import 'dart:async';

import 'push_service.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/order_model.dart';
import '../models/product_model.dart';
import '../models/service_booking_model.dart';
import 'catalog_service.dart';
import 'order_service.dart';
import 'service_booking_service.dart';

typedef Data = Map<String, dynamic>;

class FirestoreCatalog implements CatalogService {
  bool dealer = false;
  CollectionReference<Data> get _source => FirebaseFirestore.instance
      .collection(dealer ? 'dealerProducts' : 'products');
  @override
  Future<List<Product>> fetchProducts() async {
    final snapshot = await _source
        .orderBy('position')
        .get(const GetOptions(source: Source.server));
    return snapshot.docs.map((doc) => Product.fromMap(doc.data())).toList();
  }
}

/// Server timestamps are authoritative. Never publish unacknowledged writes.
Stream<List<T>> _records<T>(
  String uid,
  String collection,
  T Function(Data) decode,
) => FirebaseFirestore.instance
    .collection('users')
    .doc(uid)
    .collection(collection)
    .orderBy('createdAt', descending: true)
    .snapshots(includeMetadataChanges: true)
    .where((s) => !s.metadata.hasPendingWrites && !s.metadata.isFromCache)
    .map(
      (s) => s.docs.map((doc) {
        final data = doc.data();
        data['createdAt'] = (data['createdAt'] as Timestamp)
            .toDate()
            .toIso8601String();
        return decode(data);
      }).toList(),
    );

class FirestoreOrders implements OrderService {
  static Future<OrderModel> verifiedOrder(String uid, String orderId) async {
    final snapshot = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('orders')
        .doc(orderId)
        .get(const GetOptions(source: Source.server));
    final data = snapshot.data();
    if (data == null ||
        data['userId'] != uid ||
        data['id'] != orderId ||
        data['payment']?['status'] != 'verified' ||
        data['payment']?['mode'] != 'test') {
      throw StateError('Missing verified order');
    }
    data['createdAt'] = (data['createdAt'] as Timestamp)
        .toDate()
        .toIso8601String();
    return decodeOrder(data);
  }

  Stream<List<OrderModel>> watch(String uid) =>
      _records(uid, 'orders', decodeOrder);
  @override
  Future<List<OrderModel>> fetchOrders(String userId) => watch(userId).first;

  // Amounts are derived from validated price snapshots. Clients never write totals.
  static OrderModel decodeOrder(Data data) {
    double subtotal = 0, savings = 0;
    for (final line in data['items'] as List) {
      final price = (line['unitPriceInr'] as num).toDouble();
      final qty = line['quantity'] as int;
      subtotal += price * qty;
      savings += ((line['retailPriceInr'] as num) - price) * qty;
    }
    final gst = (subtotal * .18).round();
    final shipping =
        subtotal >= (data['roleAtOrder'] == 'dealer' ? 15000 : 2500) ? 0 : 149;
    return OrderModel.fromMap({
      ...data,
      'subtotalInr': subtotal,
      'gstInr': gst,
      'shippingInr': shipping,
      'totalInr': subtotal + gst + shipping,
      'dealerSavingsInr': savings,
    });
  }

  static Data orderDocument(OrderModel order, String id) {
    // Rules compare every snapshot against the live role-specific catalog.
    final items = order.items.map((line) => line.toMap()).toList();
    return {
      'id': id,
      'userId': order.userId,
      'roleAtOrder': order.roleAtOrder.name,
      'items': items,
      'productIds': order.items.map((line) => line.productId).toList(),
      'deliveryAddress': order.deliveryAddress,
      ...?order.pin?.fields,
      'paymentMethod': order.paymentMethod,
      'status': 'requested',
      'isSimulated': true,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  @override
  Future<OrderModel> placeOrder(OrderModel order) async {
    final ref = FirebaseFirestore.instance
        .collection('users')
        .doc(order.userId)
        .collection('orders')
        .doc();
    final data = orderDocument(order, ref.id);
    try {
      await ref.set(data);
      unawaited(Confirmations.send(order.userId, 'orders', ref.id));
      unawaited(PushService.instance.placed(order.userId, ref.id));
    } on FirebaseException catch (error, stack) {
      if (kDebugMode) {
        // Do not dump account IDs, addresses, credentials or wholesale prices.
        final summary = order.items
            .map(
              (line) =>
                  '${line.productId} qty=${line.quantity} unitType=${line.unitPriceInr.runtimeType} retailType=${line.retailPriceInr.runtimeType}',
            )
            .join(', ');
        debugPrint(
          '[checkout] users/{uid}/orders/{id} ${error.plugin}/${error.code}: '
          '${error.message} role=${order.roleAtOrder.name} items=[$summary]',
        );
        debugPrintStack(stackTrace: stack, maxFrames: 6);
      }
      rethrow;
    }
    return decodeOrder({
      ...data,
      'createdAt': order.createdAt.toIso8601String(),
    });
  }
}

class FirestoreBookings implements ServiceBookingService {
  Stream<List<ServiceBooking>> watch(String uid) =>
      _records(uid, 'bookings', (data) {
        data['preferredDate'] = (data['preferredDate'] as Timestamp)
            .toDate()
            .toIso8601String();
        return ServiceBooking.fromMap(data);
      });
  @override
  Future<List<ServiceBooking>> fetchBookings(String userId) =>
      watch(userId).first;
  @override
  Future<ServiceBooking> createBooking(ServiceBooking booking) async {
    final ref = FirebaseFirestore.instance
        .collection('users')
        .doc(booking.userId)
        .collection('bookings')
        .doc();
    final data = {...booking.toMap(), 'id': ref.id, 'status': 'requested'};
    await ref.set({
      ...data,
      'createdAt': FieldValue.serverTimestamp(),
      'preferredDate': Timestamp.fromDate(booking.preferredDate),
    });
    unawaited(Confirmations.send(booking.userId, 'bookings', ref.id));
    return ServiceBooking.fromMap(data);
  }
}
