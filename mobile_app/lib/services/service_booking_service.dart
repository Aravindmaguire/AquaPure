import '../models/service_booking_model.dart';

/// Firebase-ready service booking contract.
abstract class ServiceBookingService {
  Future<List<ServiceBooking>> fetchBookings(String userId);
  Future<ServiceBooking> createBooking(ServiceBooking booking);
}
