import 'dart:async';

import '../services/firestore_store.dart';

import 'package:flutter/foundation.dart';

import '../models/service_booking_model.dart';
import '../services/service_booking_service.dart';

/// Manages local RO service & installation bookings.
class ServiceBookingProvider extends ChangeNotifier {
  ServiceBookingProvider({required this.service});

  final ServiceBookingService service;
  List<ServiceBooking> _bookings = [];
  bool _isSubmitting = false;

  List<ServiceBooking> get bookings => List.unmodifiable(_bookings);
  bool get isSubmitting => _isSubmitting;

  StreamSubscription<List<ServiceBooking>>? _sub;
  String? _uid;
  bool syncFailed = false;
  void reset() {
    _uid = null;
    _sub?.cancel();
    _sub = null;
    _bookings = [];
    syncFailed = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> loadBookings(String userId) async {
    if (_uid == userId && _sub != null && !syncFailed) return;
    reset();
    _uid = userId;
    final service = this.service;
    if (service is FirestoreBookings) {
      _sub = service
          .watch(userId)
          .listen(
            (value) {
              if (_uid != userId) return;
              _bookings = value;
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
      _bookings = await service.fetchBookings(userId);
      notifyListeners();
    }
  }

  Future<ServiceBooking> createBooking({
    required String userId,
    required ServiceType serviceType,
    required String productModel,
    required DateTime preferredDate,
    required String timeSlot,
    required String address,
    required String phone,
    String notes = '',
  }) async {
    _isSubmitting = true;
    notifyListeners();
    try {
      final booking = ServiceBooking(
        id: 'SRV-${DateTime.now().year}-${100 + (DateTime.now().millisecondsSinceEpoch % 900)}',
        userId: userId,
        serviceType: serviceType,
        productModel: productModel.trim(),
        preferredDate: preferredDate,
        timeSlot: timeSlot,
        address: address.trim(),
        phone: phone.trim(),
        status: ServiceStatus.scheduled,
        createdAt: DateTime.now(),
        notes: notes.trim(),
      );
      final saved = await service.createBooking(booking);
      if (service is! FirestoreBookings) await loadBookings(userId);
      return saved;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }
}
