import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/api_client.dart';
import '../models/report.dart';
import '../util/quota.dart';

class AuthState extends ChangeNotifier {
  AuthState(this.api) {
    api.onUnauthorized = _handleUnauthorized;
  }

  final ApiClient api;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  bool ready = false;
  Map<String, dynamic>? user;

  /// Which draft the seller tab shows first: 'en' or 'roman_urdu'.
  String messageLanguage = 'en';

  /// Set by main.dart: closes open screens and clears cached data after logout.
  VoidCallback? onLoggedOut;

  bool get loggedIn => api.token != null;
  String get name => asStr(user?['name']);
  String get email => asStr(user?['email']);
  int? get freeChecksLeftNow => freeChecksLeft(user, DateTime.now().toUtc());
  int? get freeChecksTotal => freeChecksLimit(user);

  Future<void> init() async {
    try {
      api.token = await _storage.read(key: 'token');
      messageLanguage = (await _storage.read(key: 'lang')) ?? 'en';
    } catch (_) {
      api.token = null;
    }
    if (api.token != null) await refreshUser();
    ready = true;
    notifyListeners();
  }

  Future<void> refreshUser() async {
    try {
      final r = await api.get('/auth/me');
      user = asMap(r['user']);
      notifyListeners();
    } on ApiException {
      // 401 is handled by _handleUnauthorized; a network error keeps the old data
    }
  }

  Future<void> login(String email, String password) async {
    final r = await api.post('/auth/login', body: {'email': email, 'password': password}, authRoute: true);
    await _accept(r);
  }

  Future<void> register(String email, String password, String name) async {
    final body = <String, dynamic>{'email': email, 'password': password};
    if (name.trim().isNotEmpty) body['name'] = name.trim();
    final r = await api.post('/auth/register', body: body, authRoute: true);
    await _accept(r);
  }

  Future<void> _accept(Map<String, dynamic> r) async {
    api.token = asStr(r['token']);
    user = asMap(r['user']);
    try {
      await _storage.write(key: 'token', value: api.token);
    } catch (_) {
      // could not save the session: the user will log in again next time
    }
    notifyListeners();
  }

  Future<void> logout() async {
    api.token = null;
    user = null;
    try {
      await _storage.delete(key: 'token');
    } catch (_) {}
    notifyListeners();
    onLoggedOut?.call();
  }

  /// FR-07: deletes the account and everything linked to it on the server.
  Future<void> deleteAccount(String password) async {
    await api.delete('/auth/account', body: {'password': password}, authRoute: true);
    await logout();
  }

  Future<void> setLanguage(String lang) async {
    messageLanguage = lang;
    notifyListeners();
    try {
      await _storage.write(key: 'lang', value: lang);
    } catch (_) {}
  }

  void _handleUnauthorized() {
    if (api.token == null) return;
    logout();
  }
}
