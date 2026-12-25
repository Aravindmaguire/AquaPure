/// Supported account roles in AquaPure.
enum UserRole {
  customer('Customer'),
  dealer('Dealer');

  const UserRole(this.label);
  final String label;

  static UserRole fromString(String? value) {
    return UserRole.values.firstWhere(
      (role) => role.name.toLowerCase() == value?.toLowerCase(),
      orElse: () => UserRole.customer,
    );
  }
}

/// Authenticated user profile model, structured for seamless Firebase mapping.
class UserModel {
  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    required this.address,
    required this.city,
    this.businessName,
    this.gstNumber,
    this.dealerStatus = 'none',
    this.isSimulated = true,
  });

  final String id;
  final String name;
  final String email;
  final String phone;
  final UserRole role;
  final String address;
  final String city;
  final String? businessName;
  final String? gstNumber;
  final String dealerStatus;
  final bool isSimulated;

  bool get isDealer => role == UserRole.dealer;

  UserModel copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    UserRole? role,
    String? address,
    String? city,
    String? businessName,
    String? gstNumber,
    bool? isSimulated,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      address: address ?? this.address,
      city: city ?? this.city,
      businessName: businessName ?? this.businessName,
      gstNumber: gstNumber ?? this.gstNumber,
      dealerStatus: dealerStatus,
      isSimulated: isSimulated ?? this.isSimulated,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'role': role.name,
      'address': address,
      'city': city,
      'businessName': businessName,
      'gstNumber': gstNumber,
      'dealerStatus': dealerStatus,
      'isSimulated': isSimulated,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      email: map['email'] as String? ?? '',
      phone: map['phone'] as String? ?? '',
      dealerStatus: map['dealerStatus'] as String? ?? 'none',
      role: map['isSimulated'] != true && map['dealerStatus'] != 'approved'
          ? UserRole.customer
          : UserRole.fromString(map['role'] as String?),
      address: map['address'] as String? ?? '',
      city: map['city'] as String? ?? '',
      businessName: map['businessName'] as String?,
      gstNumber: map['gstNumber'] as String?,
      isSimulated: map['isSimulated'] as bool? ?? true,
    );
  }
}
