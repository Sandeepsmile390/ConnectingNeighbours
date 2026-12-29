import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists session bearer tokens securely on Android (Keystore-backed) and
/// safely in browser storage on Web.
class TokenStorage {
  TokenStorage();

  static const String _key = 'cn_auth_token';
  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  String? _cached;

  Future<String?> read() async {
    if (_cached != null) return _cached;
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      _cached = prefs.getString(_key);
      return _cached;
    }
    try {
      _cached = await _secure.read(key: _key);
      return _cached;
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      _cached = prefs.getString(_key);
      return _cached;
    }
  }

  Future<void> write(String token) async {
    _cached = token;
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, token);
      return;
    }
    try {
      await _secure.write(key: _key, value: token);
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, token);
    }
  }

  Future<void> clear() async {
    _cached = null;
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
      return;
    }
    try {
      await _secure.delete(key: _key);
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
    }
  }
}

