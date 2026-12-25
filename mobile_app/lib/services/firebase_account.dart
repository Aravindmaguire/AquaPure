import 'push_service.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';
import 'auth_service.dart';

class FirebaseAccount implements AuthService {
  final _auth = FirebaseAuth.instance;
  final _profiles = FirebaseFirestore.instance.collection('users');

  Future<UserModel?> restore() async {
    final user = _auth.currentUser;
    return user == null ? null : _read(user);
  }

  Future<UserModel> _read(User user) async {
    final snapshot = await _profiles
        .doc(user.uid)
        .get(const GetOptions(source: Source.server));
    if (!snapshot.exists) {
      throw const AuthException(
        'Profile missing. Retry registration using the same credentials to finish setup.',
      );
    }
    return UserModel.fromMap(snapshot.data()!);
  }

  Stream<UserModel?> watch(String uid) => _profiles
      .doc(uid)
      .snapshots()
      .map((doc) => doc.exists ? UserModel.fromMap(doc.data()!) : null);

  Future<void> updateAddress(String uid, String address, String city) =>
      _profiles.doc(uid).update({'address': address, 'city': city});

  @override
  Future<UserModel> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return await _read(result.user!);
    } on FirebaseAuthException catch (e) {
      throw AuthException(
        e.code == 'network-request-failed'
            ? 'Check your connection and try again.'
            : 'Unable to sign in. Check your email and password.',
      );
    } catch (_) {
      await signOut();
      rethrow;
    }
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
    try {
      UserCredential result;
      try {
        result = await _auth.createUserWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
      } on FirebaseAuthException catch (e) {
        if (e.code != 'email-already-in-use') rethrow;
        // Only a verified sign-in can resume an interrupted profile creation.
        result = await _auth.signInWithEmailAndPassword(
          email: email.trim(),
          password: password,
        );
      }
      final account = result.user!;
      final requested = role == UserRole.dealer;
      final profile = UserModel(
        id: account.uid,
        name: name.trim(),
        email: account.email!,
        phone: phone.trim(),
        role: UserRole.customer,
        address: address.trim(),
        city: city.trim(),
        businessName: businessName?.trim(),
        gstNumber: gstNumber?.trim(),
        isSimulated: false,
        dealerStatus: requested ? 'pending' : 'none',
      );
      final ref = _profiles.doc(account.uid);
      await FirebaseFirestore.instance.runTransaction((tx) async {
        if ((await tx.get(ref)).exists) {
          throw const AuthException(
            'Account already registered. Please sign in.',
          );
        }
        tx.set(ref, profile.toMap());
      });
      return profile;
    } on FirebaseAuthException catch (e) {
      await signOut();
      throw AuthException(
        e.code == 'weak-password'
            ? 'Choose a stronger password.'
            : 'Could not register. Check your credentials or sign in.',
      );
    } catch (_) {
      await signOut();
      rethrow;
    }
  }

  @override
  Future<void> signOut() async {
    await PushService.instance.detach();
    await _auth.signOut();
  }
}
