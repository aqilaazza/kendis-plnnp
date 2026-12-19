import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppConfig {
  AppConfig._();

  static const String apiPath = '/kendis-plnnp/kendis_api';
  static const String _cacheKey = 'cached_base_url';
  static const String _envBaseUrl =
      String.fromEnvironment('API_BASE_URL', defaultValue: '');

  static String _cachedUrl = '';

  static bool get isOverridden => _envBaseUrl.isNotEmpty;
  static bool get isWeb => kIsWeb;

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl.replaceAll(RegExp(r'/$'), '');
    }
    if (kIsWeb) return 'http://localhost$apiPath';
    return _cachedUrl;
  }

  static bool get hasResolvedBaseUrl => baseUrl.isNotEmpty;

  static Future<void> loadCachedUrl() async {
    if (_envBaseUrl.isNotEmpty || kIsWeb) return;
    final prefs = await SharedPreferences.getInstance();
    _cachedUrl = (prefs.getString(_cacheKey) ?? '').replaceAll(RegExp(r'/$'), '');
  }

  static Future<void> cacheUrl(String url) async {
    if (_envBaseUrl.isNotEmpty || kIsWeb) return;
    final normalized = url.replaceAll(RegExp(r'/$'), '');
    if (_cachedUrl == normalized) return;
    _cachedUrl = normalized;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey, normalized);
  }

  static Future<void> clearCache() async {
    _cachedUrl = '';
    if (_envBaseUrl.isNotEmpty || kIsWeb) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cacheKey);
  }
}
