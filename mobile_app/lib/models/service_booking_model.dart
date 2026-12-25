/// Supported water purifier maintenance and installation service types.
enum ServiceType {
  installation('New Installation', 'Complete wall-mount or under-sink setup'),
  roService(
    'Periodic RO Service',
    'Full sanitization, TDS check & membrane flush',
  ),
  filterReplacement(
    'Filter Replacement',
    'Sediment, carbon & mineral cartridge swap',
  ),
  repair('Breakdown Repair', 'Pump, SMPS, leakage or low-flow diagnostics'),
  amcRenewal(
    'AMC Plan Renewal',
    'Annual maintenance coverage with free visits',
  );

  const ServiceType(this.title, this.subtitle);
  final String title;
  final String subtitle;

  static ServiceType fromString(String? value) {
    return ServiceType.values.firstWhere(
      (s) => s.name == value,
      orElse: () => ServiceType.roService,
    );
  }
}

/// Booking status for technician visits.
enum ServiceStatus {
  requested('Requested'),
  scheduled('Scheduled'),
  technicianAssigned('Technician Assigned'),
  completed('Completed');

  const ServiceStatus(this.label);
  final String label;

  static ServiceStatus fromString(String? value) {
    return ServiceStatus.values.firstWhere(
      (s) => s.name == value,
      orElse: () => ServiceStatus.scheduled,
    );
  }
}

/// Local service booking model structured for future Firebase sync.
class ServiceBooking {
  const ServiceBooking({
    required this.id,
    required this.userId,
    required this.serviceType,
    required this.productModel,
    required this.preferredDate,
    required this.timeSlot,
    required this.address,
    required this.phone,
    required this.status,
    required this.createdAt,
    this.notes = '',
  });

  final String id;
  final String userId;
  final ServiceType serviceType;
  final String productModel;
  final DateTime preferredDate;
  final String timeSlot;
  final String address;
  final String phone;
  final ServiceStatus status;
  final DateTime createdAt;
  final String notes;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'serviceType': serviceType.name,
      'productModel': productModel,
      'preferredDate': preferredDate.toIso8601String(),
      'timeSlot': timeSlot,
      'address': address,
      'phone': phone,
      'status': status.name,
      'createdAt': createdAt.toIso8601String(),
      'notes': notes,
    };
  }

  factory ServiceBooking.fromMap(Map<String, dynamic> map) {
    return ServiceBooking(
      id: map['id'] as String? ?? '',
      userId: map['userId'] as String? ?? '',
      serviceType: ServiceType.fromString(map['serviceType'] as String?),
      productModel: map['productModel'] as String? ?? '',
      preferredDate:
          DateTime.tryParse(map['preferredDate'] as String? ?? '') ??
          DateTime.now(),
      timeSlot: map['timeSlot'] as String? ?? '',
      address: map['address'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      status: ServiceStatus.fromString(map['status'] as String?),
      createdAt:
          DateTime.tryParse(map['createdAt'] as String? ?? '') ??
          DateTime.now(),
      notes: map['notes'] as String? ?? '',
    );
  }
}
