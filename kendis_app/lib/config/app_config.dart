import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppConfig {
  AppConfig._();

  static const String _envBaseUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: '');

  static List<String> get candidateUrls {
    if (_envBaseUrl.isNotEmpty) {
      return [_envBaseUrl];
    }
    if (kIsWeb) {
      return ['http://localhost/kendis-plnnp/kendis_api'];
    }
    return ['http://192.168.1.10/kendis-plnnp/kendis_api'];
  }

  static const String _cacheKey = 'cached_base_url';
  static String _cachedUrl = '';

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    return _cachedUrl.isNotEmpty ? _cachedUrl : candidateUrls.first;
  }

  static Future<void> loadCachedUrl() async {
    if (_envBaseUrl.isNotEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    _cachedUrl = prefs.getString(_cacheKey) ?? '';
  }

  static Future<void> cacheUrl(String url) async {
    if (_envBaseUrl.isNotEmpty) return;
    final normalized = url.replaceAll(RegExp(r'/$'), '');
    if (_cachedUrl == normalized) return;
    _cachedUrl = normalized;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, normalized);
  }

  static Future<void> clearCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cacheKey);
    _cachedUrl = '';
  }
}
