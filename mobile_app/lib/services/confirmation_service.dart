import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class Confirmations {
  static const origin = String.fromEnvironment('CONFIRMATION_API_ORIGIN');
  static Uri? endpoint(String value) {
    final base = Uri.tryParse(value);
    if (base == null ||
        base.scheme != 'https' ||
        base.host.isEmpty ||
        base.userInfo.isNotEmpty ||
        base.hasQuery ||
        base.hasFragment ||
        (base.path.isNotEmpty && base.path != '/')) {
      return null;
    }
    return base.resolve('/api/confirmations');
  }

  static bool get offerVerification =>
      const bool.fromEnvironment('ENABLE_EMAIL_VERIFICATION') &&
      endpoint(origin) != null &&
      FirebaseAuth.instance.currentUser?.emailVerified == false;

  static Future<void> send(String uid, String kind, String id) async {
    try {
      final url = endpoint(origin);
      if (url == null) return;
      final user = FirebaseAuth.instance.currentUser;
      if (user == null || user.uid != uid) return;
      final token = await user.getIdToken();
      if (token == null) return;
      final response = await http
          .post(
            url,
            headers: {
              'Authorization': 'Bearer $token',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'kind': kind, 'id': id}),
          )
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200 ||
          jsonDecode(response.body)['ok'] != true) {
        debugPrint('Confirmation unavailable. Record saved.');
      }
    } catch (_) {
      debugPrint('Confirmation unavailable. Record saved.');
    }
  }
}
