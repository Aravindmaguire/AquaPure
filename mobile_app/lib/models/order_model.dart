import 'delivery_pin.dart';
import 'user_model.dart';

/// Lifecycle states for a local/simulated order.
enum OrderStatus {
  requested('Requested'),
  confirmed('Confirmed'),
  processing('Processing'),
  dispatched('Dispatched'),
  delivered('Delivered');

  const OrderStatus(this.label);
  final String label;

  static OrderStatus fromString(String? value) {
    return OrderStatus.values.firstWhere(
      (s) => s.name.toLowerCase() == value?.toLowerCase(),
      orElse: () => OrderStatus.confirmed,
    );
  }
}

/// Snapshot of an ordered item stored in local order history.
class OrderLineItem {
  const OrderLineItem({
    required this.productId,
    required this.productName,
    required this.imagePath,
    required this.quantity,
    required this.unitPriceInr,
    this.retailPriceInr,
  });

  final String productId;
  final String productName;
  final String imagePath;
  final int quantity;
  final num unitPriceInr;
  final num? retailPriceInr;

  double get lineTotalInr => unitPriceInr.toDouble() * quantity;

  Map<String, dynamic> toMap() {
    return {
      'productId': productId,
      'productName': productName,
      'imagePath': imagePath,
      'quantity': quantity,
      'unitPriceInr': unitPriceInr,
      if (retailPriceInr != null) 'retailPriceInr': retailPriceInr,
    };
  }

  factory OrderLineItem.fromMap(Map<String, dynamic> map) {
    return OrderLineItem(
      productId: map['productId'] as String? ?? '',
      productName: map['productName'] as String? ?? '',
      imagePath: map['imagePath'] as String? ?? '',
      quantity: map['quantity'] as int? ?? 1,
      retailPriceInr: map['retailPriceInr'] as num?,
      unitPriceInr: map['unitPriceInr'] as num? ?? 0,
    );
  }
}

/// Local order record ready for Firestore serialization.
class OrderModel {
  const OrderModel({
    required this.id,
    required this.userId,
    required this.roleAtOrder,
    required this.items,
    required this.subtotalInr,
    required this.gstInr,
    required this.shippingInr,
    required this.totalInr,
    required this.dealerSavingsInr,
    required this.deliveryAddress,
    this.pin,
    required this.paymentMethod,
    required this.status,
    required this.createdAt,
    this.isSimulated = true,
  });

  final String id;
  final String userId;
  final UserRole roleAtOrder;
  final List<OrderLineItem> items;
  final double subtotalInr;
  final double gstInr;
  final double shippingInr;
  final double totalInr;
  final double dealerSavingsInr;
  final String deliveryAddress;
  final DeliveryPin? pin;
  final String paymentMethod;
  final OrderStatus status;
  final DateTime createdAt;
  final bool isSimulated;

  int get totalUnits => items.fold(0, (sum, item) => sum + item.quantity);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'roleAtOrder': roleAtOrder.name,
      'items': items.map((e) => e.toMap()).toList(),
      'subtotalInr': subtotalInr,
      'gstInr': gstInr,
      'shippingInr': shippingInr,
      'totalInr': totalInr,
      'dealerSavingsInr': dealerSavingsInr,
      'deliveryAddress': deliveryAddress,
      ...?pin?.fields,
      'paymentMethod': paymentMethod,
      'status': status.name,
      'createdAt': createdAt.toIso8601String(),
      'isSimulated': isSimulated,
    };
  }

  factory OrderModel.fromMap(Map<String, dynamic> map) {
    return OrderModel(
      id: map['id'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      roleAtOrder: UserRole.fromString(map['roleAtOrder'] as String?),
      items: (map['items'] as List? ?? const [])
          .map(
            (e) => OrderLineItem.fromMap(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
      subtotalInr: (map['subtotalInr'] as num?)?.toDouble() ?? 0,
      gstInr: (map['gstInr'] as num?)?.toDouble() ?? 0,
      shippingInr: (map['shippingInr'] as num?)?.toDouble() ?? 0,
      totalInr: (map['totalInr'] as num?)?.toDouble() ?? 0,
      dealerSavingsInr: (map['dealerSavingsInr'] as num?)?.toDouble() ?? 0,
      pin: DeliveryPin.read(map),
      deliveryAddress: map['deliveryAddress'] as String? ?? '',
      paymentMethod: map['paymentMethod'] as String? ?? '',
      status: OrderStatus.fromString(map['status'] as String?),
      createdAt:
          DateTime.tryParse(map['createdAt'] as String? ?? '') ??
          DateTime.now(),
      isSimulated: map['isSimulated'] as bool? ?? true,
    );
  }
}
