import '../core/utils/app_logger.dart';
import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../core/config/api_config.dart';

class AuthService {
  static const _storage = FlutterSecureStorage(
    // ignore: deprecated_member_use
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static const _tokenKey = 'jwt_token';
  static const _tokenExpiryKey = 'jwt_expiry';

  static String? _cachedToken;

  static Future<String?> getToken() async {
    if (_cachedToken != null) return _cachedToken;
    _cachedToken = await _storage.read(key: _tokenKey);
    return _cachedToken;
  }

  static Future<void> saveToken(String token) async {
    _cachedToken = token;
    await _storage.write(key: _tokenKey, value: token);

    final payload = _decodePayload(token);
    if (payload != null && payload['exp'] != null) {
      await _storage.write(
        key: _tokenExpiryKey,
        value: payload['exp'].toString(),
      );
    }
  }

  static Future<void> clearToken() async {
    _cachedToken = null;
    await _storage.delete(key: _tokenKey);
    await _storage.delete(key: _tokenExpiryKey);
  }

  static Future<bool> isTokenExpired() async {
    final expiryStr = await _storage.read(key: _tokenExpiryKey);
    if (expiryStr == null) return true;

    final expiry = int.tryParse(expiryStr);
    if (expiry == null) return true;

    final expiryDate = DateTime.fromMillisecondsSinceEpoch(expiry * 1000);
    return DateTime.now().isAfter(expiryDate);
  }

  static Future<bool> hasToken() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  /// Returns a valid token, refreshing if needed. Returns null if auth fails entirely.
  static Future<String?> getValidToken() async {
    final token = await getToken();
    if (token == null) return null;

    if (!await isTokenExpired()) return token;

    final refreshed = await refreshToken();
    return refreshed ? await getToken() : null;
  }

  static Future<bool> refreshToken() async {
    final token = await getToken();
    if (token == null) return false;

    try {
      final response = await http
          .post(
            Uri.parse('${ApiConfig.backendUrl}/api/user/refresh-token'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final newToken = data['data']?['token'] as String?;
        if (newToken != null) {
          await saveToken(newToken);
          return true;
        }
      }
      return false;
    } catch (e) {
      AppLogger.e('AuthService: Token refresh error: $e');
      return false;
    }
  }

  /// Build authorization headers for API requests.
  /// Uses JWT Bearer token. Throws if no valid token is available.
  static Future<Map<String, String>> authHeaders({
    String? deviceId,
    bool includeContentType = true,
  }) async {
    final headers = <String, String>{};
    if (includeContentType) {
      headers['Content-Type'] = 'application/json';
    }

    final token = await getValidToken();
    if (token != null) {
      headers['Authorization'] = 'Bearer $token';
    } else {
      // Token expired and refresh failed — clear stale token and signal re-auth
      await clearToken();
      throw AuthException('Authentication expired. Please re-register.');
    }

    if (deviceId != null) {
      headers['x-device-id'] = deviceId;
    }

    return headers;
  }

  /// Headers for the register endpoint (API key, no JWT).
  static Map<String, String> registerHeaders({String? deviceId}) {
    return {
      'Content-Type': 'application/json',
      'x-api-key': ApiConfig.apiKey,
      if (deviceId != null) 'x-device-id': deviceId,
    };
  }

  static Map<String, dynamic>? _decodePayload(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final payload = parts[1];
      final normalized = base64Url.normalize(payload);
      final decoded = utf8.decode(base64Url.decode(normalized));
      return jsonDecode(decoded) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }
}

/// Thrown when authentication has expired and re-registration is required.
class AuthException implements Exception {
  final String message;
  AuthException(this.message);

  @override
  String toString() => 'AuthException: $message';
}
