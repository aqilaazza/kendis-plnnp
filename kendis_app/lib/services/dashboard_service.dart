import 'package:flutter/foundation.dart';
import '../core/api_client.dart';
import '../models/dashboard_model.dart';

class DashboardService {
  /// Menggabungkan data dari endpoint profil/dashboard.php dan
  /// dashboard/statistik.php menjadi satu [DashboardModel].
  static Future<DashboardModel> load() async {
    final dashRes = await ApiClient.get('/profil/dashboard.php');
    final dashData = dashRes['data'] as Map<String, dynamic>;
    
    if (kDebugMode) {
      debugPrint('=== JSON PROFIL ===');
      debugPrint(dashData.toString());
    }

    try {
      final ringkasanRes = await ApiClient.get('/penugasan/ringkasan.php?periode=bulan_ini');
      final ringkasanData = ringkasanRes['data'] as Map<String, dynamic>;
      
      if (kDebugMode) {
        debugPrint('=== JSON RINGKASAN ===');
        debugPrint(ringkasanData.toString());
      }

      dashData.addAll(ringkasanData);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('=== ERROR API RINGKASAN ===');
        debugPrint(e.toString());
      }
    }

    try {
      final statRes = await ApiClient.get('/dashboard/statistik.php');
      final statData = statRes['data'] as Map<String, dynamic>;
      
      if (kDebugMode) {
        debugPrint('=== JSON STATISTIK ===');
        debugPrint(statData.toString());
      }

      dashData.addAll(statData);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('=== ERROR API STATISTIK ===');
        debugPrint(e.toString());
      }
    }

    return DashboardModel.fromJson(dashData);
  }
}
