import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../config/app_config.dart';

class ServerDiscovery {
  static const int _batchSize = 48;
  static const Duration _connectTimeout = Duration(milliseconds: 350);
  static const Duration _readTimeout = Duration(milliseconds: 700);

  static Future<String?> discover() async {
    final prefixes = await _localPrefixes();
    for (final prefix in prefixes) {
      final found = await _scanPrefix(prefix);
      if (found != null) return found;
    }
    return null;
  }

  static Future<bool> healthCheck(String baseUrl) async {
    final normalized = baseUrl.replaceAll(RegExp(r'/$'), '');
    final client = HttpClient()..connectionTimeout = _connectTimeout;
    try {
      final req = await client
          .getUrl(Uri.parse('$normalized/health.php'))
          .timeout(_connectTimeout);
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final res = await req.close().timeout(_readTimeout);
      if (res.statusCode != 200) return false;
      final body = await res.transform(utf8.decoder).join().timeout(_readTimeout);
      final data = jsonDecode(body);
      return data is Map && data['status'] == true && data['data'] is Map && data['data']['app'] == 'kendis-driver-api';
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  static Future<List<String>> _localPrefixes() async {
    final prefixes = <String>[];
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (_isPrivateIpv4(ip)) {
            final parts = ip.split('.');
            if (parts.length == 4) {
              final prefix = '${parts[0]}.${parts[1]}.${parts[2]}.';
              if (!prefixes.contains(prefix)) prefixes.add(prefix);
            }
          }
        }
      }
    } catch (_) {}
    return prefixes;
  }

  static bool _isPrivateIpv4(String ip) {
    final parts = ip.split('.');
    if (parts.length != 4) return false;
    final nums = parts.map((p) => int.tryParse(p)).toList();
    if (nums.any((n) => n == null)) return false;
    final a = nums[0]!;
    final b = nums[1]!;
    if (a == 10) return true;
    if (a == 172 && b >= 16 && b <= 31) return true;
    if (a == 192 && b == 168) return true;
    return false;
  }

  static Future<String?> _scanPrefix(String prefix) async {
    for (var start = 1; start <= 254; start += _batchSize) {
      final end = (start + _batchSize - 1).clamp(1, 254);
      final futures = <Future<String?>>[];
      for (var i = start; i <= end; i++) {
        futures.add(_probeHost('$prefix$i'));
      }
      final results = await Future.wait(futures);
      for (final url in results) {
        if (url != null) return url;
      }
    }
    return null;
  }

  static Future<String?> _probeHost(String host) async {
    final baseUrl = 'http://$host${AppConfig.apiPath}';
    final ok = await healthCheck(baseUrl);
    return ok ? baseUrl : null;
  }
}
