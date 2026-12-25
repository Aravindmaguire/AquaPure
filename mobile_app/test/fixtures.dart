import 'dart:io';

import 'package:water_purifier_app/models/user_model.dart';
import 'package:water_purifier_app/models/product_model.dart';
import 'package:water_purifier_app/models/order_model.dart';
import 'package:water_purifier_app/models/service_booking_model.dart';
import 'package:water_purifier_app/services/auth_service.dart';
import 'package:water_purifier_app/services/catalog_service.dart';
import 'package:water_purifier_app/services/local_history.dart';
import 'package:water_purifier_app/services/order_service.dart';
import 'package:water_purifier_app/services/service_booking_service.dart';
import 'package:water_purifier_app/data/mock_products.dart';

class TestCatalog implements CatalogService {
  @override
  Future<List<Product>> fetchProducts() async => MockProducts.all;
}

/// Local simulated authentication service with seeded Customer & Dealer accounts.
class MockAuthService implements AuthService {
  final Map<String, _MockCredential> _accounts = {
    'customer@aquapure.in': _MockCredential(
      password: 'password123',
      user: const UserModel(
        id: 'USR-CUST-101',
        name: 'Aarav Sharma',
        email: 'customer@aquapure.in',
        phone: '+91 98765 43210',
        role: UserRole.customer,
        address: '42, Indiranagar 100 Feet Road',
        city: 'Bengaluru',
      ),
    ),
    'dealer@aquapure.in': _MockCredential(
      password: 'password123',
      user: const UserModel(
        id: 'USR-DLR-204',
        name: 'Vikram Patel',
        email: 'dealer@aquapure.in',
        phone: '+91 98250 11890',
        role: UserRole.dealer,
        businessName: 'PureFlow Enterprises',
        gstNumber: '24AABCP4821K1Z9',
        address: 'Plot 18, GIDC Water Equipment Hub, Naroda',
        city: 'Ahmedabad',
      ),
    ),
  };

  @override
  Future<UserModel> signIn({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final normalizedEmail = email.trim().toLowerCase();
    final record = _accounts[normalizedEmail];

    if (record == null) {
      throw AuthException(
        'No simulated account found for $normalizedEmail. '
        'Use Demo Customer / Demo Dealer or register a new account.',
      );
    }
    if (record.password != password) {
      throw AuthException('Incorrect password. Demo password is password123.');
    }
    return record.user;
  }

  @override
  Future<UserModel> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required UserRole role,
    required String address,
    required String city,
    String? businessName,
    String? gstNumber,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    final normalizedEmail = email.trim().toLowerCase();
    if (_accounts.containsKey(normalizedEmail)) {
      throw AuthException('An account with this email already exists.');
    }

    final newUser = UserModel(
      id: 'USR-SESSION-${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim(),
      email: normalizedEmail,
      phone: phone.trim(),
      role: role,
      address: address.trim(),
      city: city.trim(),
      businessName: role == UserRole.dealer ? businessName?.trim() : null,
      gstNumber: role == UserRole.dealer
          ? gstNumber?.trim().toUpperCase()
          : null,
    );

    _accounts[normalizedEmail] = _MockCredential(
      password: password,
      user: newUser,
    );
    return newUser;
  }

  @override
  Future<void> signOut() async {
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }

  UserModel get demoCustomer => _accounts['customer@aquapure.in']!.user;
  UserModel get demoDealer => _accounts['dealer@aquapure.in']!.user;
}

class _MockCredential {
  const _MockCredential({required this.password, required this.user});
  final String password;
  final UserModel user;
}

/// Offline order store seeded with realistic historical orders.
class MockOrderService implements OrderService {
  MockOrderService([Directory? directory])
    : history = LocalHistory(
        'orders',
        directory,
        OrderModel.fromMap,
        (item) => item.toMap(),
      );
  final LocalHistory<OrderModel> history;
  final List<OrderModel> _orders = [
    OrderModel(
      id: 'AQP-2026-8412',
      userId: 'USR-CUST-101',
      roleAtOrder: UserRole.customer,
      items: const [
        OrderLineItem(
          productId: 'AQ-PUR-001',
          productName: 'AquaPure Aura Pro 12L RO+UV+UF',
          imagePath: 'assets/images/products/purifier_wall_ro.jpg',
          quantity: 1,
          unitPriceInr: 18490,
        ),
        OrderLineItem(
          productId: 'AQ-SPR-001',
          productName: 'AquaPure Digital TDS & Temp Meter Pen',
          imagePath: 'assets/images/products/part_tds_flow.jpg',
          quantity: 1,
          unitPriceInr: 499,
        ),
      ],
      subtotalInr: 18989,
      gstInr: 3418,
      shippingInr: 0,
      totalInr: 22407,
      dealerSavingsInr: 0,
      deliveryAddress: '42, Indiranagar 100 Feet Road, Bengaluru',
      paymentMethod: 'Simulated UPI',
      status: OrderStatus.delivered,
      createdAt: DateTime(2026, 12, 10, 14, 25),
    ),
    OrderModel(
      id: 'AQP-2026-9075',
      userId: 'USR-DLR-204',
      roleAtOrder: UserRole.dealer,
      items: const [
        OrderLineItem(
          productId: 'AQ-FLT-005',
          productName: 'AquaPure UltraMem 80 GPD High-TDS RO Membrane',
          imagePath: 'assets/images/products/filter_membrane.png',
          quantity: 20,
          unitPriceInr: 820,
        ),
        OrderLineItem(
          productId: 'AQ-PMP-001',
          productName: 'AquaPure Force 75 GPD RO Booster Pump',
          imagePath: 'assets/images/products/pump_booster.png',
          quantity: 10,
          unitPriceInr: 1450,
        ),
      ],
      subtotalInr: 30900,
      gstInr: 5562,
      shippingInr: 0,
      totalInr: 36462,
      dealerSavingsInr: 21800,
      deliveryAddress: 'Plot 18, GIDC Water Equipment Hub, Naroda, Ahmedabad',
      paymentMethod: 'Dealer Net-30 Credit (Simulated)',
      status: OrderStatus.dispatched,
      createdAt: DateTime(2026, 12, 19, 11, 10),
    ),
  ];

  @override
  Future<List<OrderModel>> fetchOrders(String userId) async {
    return List.unmodifiable([
      ...await history.read(userId),
      ..._orders.where((item) => item.userId == userId),
    ]);
  }

  @override
  Future<OrderModel> placeOrder(OrderModel order) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await history.prepend(order.userId, order);
    return order;
  }
}

/// Offline service booking store seeded with one upcoming visit.
class MockServiceBookingService implements ServiceBookingService {
  MockServiceBookingService([Directory? directory])
    : history = LocalHistory(
        'bookings',
        directory,
        ServiceBooking.fromMap,
        (item) => item.toMap(),
      );
  final LocalHistory<ServiceBooking> history;
  final List<ServiceBooking> _bookings = [
    ServiceBooking(
      id: 'SRV-2026-309',
      userId: 'USR-CUST-101',
      serviceType: ServiceType.roService,
      productModel: 'AquaPure Aura Pro 12L RO+UV+UF',
      preferredDate: DateTime(2026, 12, 28),
      timeSlot: '10:00 AM - 12:00 PM',
      address: '42, Indiranagar 100 Feet Road, Bengaluru',
      phone: '+91 98765 43210',
      status: ServiceStatus.technicianAssigned,
      createdAt: DateTime(2026, 12, 22, 16, 40),
      notes: 'Annual membrane flush & TDS check requested.',
    ),
  ];

  @override
  Future<List<ServiceBooking>> fetchBookings(String userId) async {
    return List.unmodifiable([
      ...await history.read(userId),
      ..._bookings.where((item) => item.userId == userId),
    ]);
  }

  @override
  Future<ServiceBooking> createBooking(ServiceBooking booking) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await history.prepend(booking.userId, booking);
    return booking;
  }
}
