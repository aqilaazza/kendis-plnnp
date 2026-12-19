import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../services/server_discovery.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, [this.statusCode]);
  @override
  String toString() => message;
}

const _kRequestTimeout = Duration(seconds: 60);

class ApiClient {
  static Future<String>? _resolving;
  static bool _sessionValidated = false;

  static Future<Map<String, dynamic>> get(String endpoint) async {
    final token = await _getToken();
    return _requestWithRediscovery((url) async {
      final res = await http
          .get(Uri.parse('$url$endpoint'), headers: _headers(token))
          .timeout(_kRequestTimeout);
      return res;
    });
  }

  static Future<Map<String, dynamic>> post(
      String endpoint, Map<String, dynamic> body) async {
    final token = await _getToken();
    return _requestWithRediscovery((url) async {
      final res = await http
          .post(
            Uri.parse('$url$endpoint'),
            headers: _headers(token),
            body: jsonEncode(body),
          )
          .timeout(_kRequestTimeout);
      return res;
    });
  }

  static Future<Map<String, dynamic>> postMultipart(
    String endpoint,
    Map<String, String> fields,
    Map<String, ({Uint8List bytes, String name})> files,
  ) async {
    final token = await _getToken();
    return _requestWithRediscovery((url) async {
      final request = http.MultipartRequest('POST', Uri.parse('$url$endpoint'));
      if (token != null) {
        request.headers['Authorization'] = 'Bearer $token';
      }
      request.fields.addAll(fields);
      for (final entry in files.entries) {
        final file = entry.value;
        request.files.add(
          http.MultipartFile.fromBytes(entry.key, file.bytes, filename: file.name),
        );
      }
      final streamedRes = await request.send().timeout(_kRequestTimeout);
      return http.Response.fromStream(streamedRes);
    });
  }

  static Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  static Map<String, String> _headers(String? token) => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  static Future<String> _ensureBaseUrl({bool force = false}) {
    final inFlight = _resolving;
    if (inFlight != null) return inFlight;
    final future = _ensureBaseUrlInner(force: force);
    _resolving = future;
    return future.whenComplete(() {
      if (identical(_resolving, future)) _resolving = null;
    });
  }

  static Future<String> _ensureBaseUrlInner({bool force = false}) async {
    if (AppConfig.isOverridden || AppConfig.isWeb) {
      return AppConfig.baseUrl;
    }

    final cached = AppConfig.baseUrl;
    if (!force && cached.isNotEmpty) {
      if (_sessionValidated) return cached;
      final ok = await ServerDiscovery.healthCheck(cached);
      if (ok) {
        _sessionValidated = true;
        return cached;
      }
      await AppConfig.clearCache();
      _sessionValidated = false;
    }

    final discovered = await ServerDiscovery.discover();
    if (discovered != null && discovered.isNotEmpty) {
      await AppConfig.cacheUrl(discovered);
      _sessionValidated = true;
      return discovered;
    }

    _sessionValidated = false;
    throw ApiException('Tidak dapat menemukan server di jaringan Wi-Fi ini');
  }

  static Future<Map<String, dynamic>> _requestWithRediscovery(
    Future<http.Response> Function(String url) requestFn,
  ) async {
    final baseUrl = await _ensureBaseUrl();
    try {
      final res = await requestFn(baseUrl);
      return _handleResponse(res);
    } on ApiException {
      rethrow;
    } catch (_) {
      if (AppConfig.isOverridden || AppConfig.isWeb) {
        throw ApiException('Tidak dapat terhubung ke server');
      }
      await AppConfig.clearCache();
      _sessionValidated = false;
      final rediscovered = await _ensureBaseUrl(force: true);
      try {
        final res = await requestFn(rediscovered);
        return _handleResponse(res);
      } on ApiException {
        rethrow;
      } catch (e) {
        throw ApiException('Tidak dapat terhubung ke server: $e');
      }
    }
  }

  static Map<String, dynamic> _handleResponse(http.Response res) {
    Map<String, dynamic> body;
    try {
      body = jsonDecode(res.body) as Map<String, dynamic>;
    } catch (_) {
      throw ApiException(
        'Respons server tidak valid (${res.statusCode}). Body: ${res.body.length > 200 ? '${res.body.substring(0, 200)}...' : res.body}',
        res.statusCode,
      );
    }

    if (res.statusCode >= 200 &&
        res.statusCode < 300 &&
        body['status'] == true) {
      return body;
    }
    throw ApiException(body['message'] ?? 'Terjadi kesalahan', res.statusCode);
  }
}
