import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const _origin = String.fromEnvironment('PUSH_API_ORIGIN');
const _key = 'aquapure.push.session';
final _storage = SharedPreferencesAsync();
final _notifications = FlutterLocalNotificationsPlugin();

bool matchesPush(String? uid, String? stored, Object? session) =>
    uid != null &&
    session is String &&
    RegExp(r'^[0-9a-f]{64}$').hasMatch(session) &&
    stored == '$uid:$session';

@pragma('vm:entry-point')
Future<void> backgroundPush(RemoteMessage message) async {
  await Firebase.initializeApp();
  await _display(message);
}

// Data-only FCM messages let us check the current account even in the background.
Future<void> _display(RemoteMessage message) async {
  try {
    final data = message.data;
    final event = data['event'], body = data['body'];
    if (event is! String ||
        !RegExp(r'^[a-f0-9]{64}$').hasMatch(event) ||
        body is! String) {
      return;
    }
    Future<bool> active() async {
      final stored = await _storage.getString(_key);
      return matchesPush(
        FirebaseAuth.instance.currentUser?.uid,
        stored,
        data['session'],
      );
    }

    if (!await active()) return;
    await _notifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_push'),
      ),
    );
    final id = int.parse(event.substring(0, 7), radix: 16);
    if (!await active()) return;
    await _notifications.show(
      id: id,
      title: 'AquaPure',
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'aquapure_updates',
          'Order and account updates',
          importance: Importance.high,
          priority: Priority.high,
          visibility: NotificationVisibility.private,
          onlyAlertOnce: true,
        ),
      ),
    );
    if (!await active()) await _notifications.cancel(id: id);
  } catch (_) {
    debugPrint('AquaPure could not display an update.');
  }
}

class PushService with WidgetsBindingObserver {
  PushService._();
  static final instance = PushService._();
  final Uri? _base = Uri.tryParse(_origin);
  bool get enabled =>
      _base != null &&
      _base.scheme == 'https' &&
      _base.host.isNotEmpty &&
      _base.userInfo.isEmpty &&
      !_base.hasQuery &&
      !_base.hasFragment &&
      (_base.path.isEmpty || _base.path == '/');
  String? _owner;
  int _revision = 0;
  bool _syncing = false;
  bool _pending = false;
  DateTime? _updated;

  void start() {
    if (!enabled) return;
    FirebaseMessaging.onBackgroundMessage(backgroundPush);
    FirebaseMessaging.onMessage.listen(_display);
    // This app targets registration tokens. onRegistered requires switching the
    // entire Android installation and the server sender to FID addressing.
    // ignore: deprecated_member_use
    FirebaseMessaging.instance.onTokenRefresh.listen(
      (_) {
        unawaited(_sync());
      },
      onError: (Object _) {
        debugPrint('Push token refresh unavailable.');
      },
    );
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !_syncing &&
        (_updated == null ||
            DateTime.now().difference(_updated!) > const Duration(days: 1))) {
      unawaited(_sync());
    }
  }

  Future<void> _post(String uid, Map<String, String> body) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != uid) return;
    final token = await user.getIdToken();
    if (token == null) return;
    final response = await http
        .post(
          _base!.resolve('/api/push'),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200 || jsonDecode(response.body)['ok'] != true) {
      throw StateError('Push request failed');
    }
  }

  void signedIn(String uid) {
    if (!enabled) return;
    _owner = uid;
    _revision++;
    _updated = null;
    unawaited(_sync(prompt: true));
  }

  Future<void> _sync({bool prompt = false}) async {
    final uid = _owner, version = _revision;
    if (uid == null) return;
    if (_syncing) {
      _pending = true;
      return;
    }
    _syncing = true;
    try {
      final fcm = FirebaseMessaging.instance;
      final permission = prompt
          ? await fcm.requestPermission()
          : await fcm.getNotificationSettings();
      if (version != _revision ||
          permission.authorizationStatus != AuthorizationStatus.authorized) {
        return;
      }
      // Keep token addressing paired with onTokenRefresh above.
      // ignore: deprecated_member_use
      final token = await fcm.getToken().timeout(const Duration(seconds: 15));
      if (token == null || version != _revision) return;
      final stored = await _storage.getString(_key);
      final random = Random.secure();
      final session = stored != null && stored.startsWith('$uid:')
          ? stored.substring(uid.length + 1)
          : List.generate(
              32,
              (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
            ).join();
      if (version != _revision) return;
      await _storage.setString(_key, '$uid:$session');
      if (version != _revision) return;
      await _post(uid, {
        'action': 'register',
        'token': token,
        'session': session,
      });
      if (version == _revision) _updated = DateTime.now();
    } catch (_) {
      _updated = null;
      debugPrint('Push registration unavailable. Will retry on resume.');
    } finally {
      _syncing = false;
      if (_pending) {
        _pending = false;
        unawaited(_sync(prompt: version != _revision));
      }
    }
  }

  Future<void> placed(String uid, String id) async {
    if (!enabled) return;
    try {
      await _post(uid, {'action': 'placed', 'id': id});
    } catch (_) {
      debugPrint('Order saved. Push dispatch unavailable.');
    }
  }

  Future<void> detach() async {
    if (!enabled) return;
    _revision++;
    _owner = null;
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      final stored = await _storage.getString(_key);
      await _storage.remove(_key);
      await _notifications.cancelAll();
      if (uid != null && stored != null && stored.startsWith('$uid:')) {
        await _post(uid, {
          'action': 'remove',
          'session': stored.substring(uid.length + 1),
        }).timeout(const Duration(seconds: 3));
      }
    } catch (_) {
      debugPrint('Push cleanup incomplete.');
    }
  }
}
