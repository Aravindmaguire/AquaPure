import '../services/push_service.dart';

import 'package:flutter/foundation.dart';

import '../models/user_model.dart';
import '../services/auth_service.dart';

import 'dart:async';

import '../services/firebase_account.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({required this.authService});

  final AuthService authService;
  StreamSubscription<UserModel?>? _subscription;
  Future<void> restore() async {
    final service = authService;
    if (service is! FirebaseAccount) return;
    try {
      _currentUser = await service.restore();
      _watch();
    } catch (_) {
      await service.signOut();
      _errorMessage = 'Unable to restore your profile. Please sign in again.';
    }
  }

  void _watch() {
    final service = authService;
    final uid = _currentUser?.id;
    if (service is! FirebaseAccount || uid == null) return;
    PushService.instance.signedIn(uid);
    _subscription?.cancel();
    _subscription = service
        .watch(uid)
        .listen(
          (user) {
            if (_currentUser?.id != uid) return;
            if (user == null) {
              signOut();
              return;
            }
            _currentUser = user;
            notifyListeners();
          },
          onError: (Object error) {
            if (_currentUser?.id == uid) signOut();
          },
        );
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  UserModel? _currentUser;
  bool _isLoading = false;
  String? _errorMessage;

  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  UserRole get currentRole => _currentUser?.role ?? UserRole.customer;
  bool get isDealer => currentRole == UserRole.dealer;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  Future<bool> signIn({required String email, required String password}) async {
    _setLoading(true);
    _errorMessage = null;
    try {
      _currentUser = await authService.signIn(email: email, password: password);
      _watch();
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Unable to sign in right now. Please try again.';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<bool> register({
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
    _setLoading(true);
    _errorMessage = null;
    try {
      _currentUser = await authService.register(
        name: name,
        email: email,
        phone: phone,
        password: password,
        role: role,
        address: address,
        city: city,
        businessName: businessName,
        gstNumber: gstNumber,
      );
      _watch();
      return true;
    } on AuthException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _errorMessage = 'Unable to register account. Please try again.';
      return false;
    } finally {
      _setLoading(false);
    }
  }

  Future<void> updateDeliveryAddress({
    required String address,
    required String city,
  }) async {
    if (_currentUser == null) return;
    final service = authService;
    if (service is FirebaseAccount) {
      await service.updateAddress(
        _currentUser!.id,
        address.trim(),
        city.trim(),
      );
      return;
    }
    _currentUser = _currentUser!.copyWith(
      address: address.trim(),
      city: city.trim(),
    );
    notifyListeners();
  }

  Future<void> signOut() async {
    await _subscription?.cancel();
    await authService.signOut();
    _currentUser = null;
    _errorMessage = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}
