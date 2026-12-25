import '../models/user_model.dart';

/// Firebase-ready authentication contract.

abstract class AuthService {
  Future<UserModel> signIn({required String email, required String password});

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
  });

  Future<void> signOut();
}

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;

  @override
  String toString() => message;
}
