import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/api_client.dart';
import '../core/navigation_service.dart';
import '../firebase_options.dart';
import '../screens/kegiatan/kegiatan_screen.dart';
import '../screens/penugasan/penugasan_detail_screen.dart';
import 'penugasan_popup_screen.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

Map<String, dynamic>? _pendingTapData;

const AndroidNotificationChannel channel = AndroidNotificationChannel(
  'penugasan_channel',
  'Penugasan Driver',
  description: 'Notifikasi perintah penugasan untuk driver',
  importance: Importance.max,
  playSound: true,
  enableVibration: true,
);

Future<void> _initLocalNotifications() async {
  if (kIsWeb) return;

  const android = AndroidInitializationSettings('@mipmap/ic_launcher');
  const settings = InitializationSettings(android: android);
  await flutterLocalNotificationsPlugin.initialize(
    settings,
    onDidReceiveNotificationResponse: (response) {
      final payload = response.payload;
      if (payload == null || payload.isEmpty) return;
      try {
        final decoded = jsonDecode(payload);
        if (decoded is Map) {
          unawaited(_handleTapData(
            decoded.map((key, value) => MapEntry(key.toString(), value)),
          ));
        }
      } catch (_) {}
    },
  );

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (kIsWeb) return;

  await _initLocalNotifications();
  await showLocalNotification(message);
}

Future<void> initFCM() async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  if (!kIsWeb) {
    await _initLocalNotifications();
    await _captureLocalLaunchTap();
  }

  await FirebaseMessaging.instance.requestPermission(
    alert: true,
    badge: true,
    sound: true,
  );

  if (!kIsWeb) {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  }

  FirebaseMessaging.onMessage.listen((message) {
    showLocalNotification(message);
    unawaited(showPenugasanOverlay(message));
  });

  FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageTap);

  try {
    final initial = await FirebaseMessaging.instance.getInitialMessage();
    if (initial != null) {
      _pendingTapData = initial.data;
    }
  } catch (_) {}

  FirebaseMessaging.instance.onTokenRefresh.listen((token) {
    unawaited(registerTokenToBackend(token: token));
  });

  unawaited(registerTokenToBackend());
}

Future<void> _captureLocalLaunchTap() async {
  if (kIsWeb) return;

  try {
    final details =
        await flutterLocalNotificationsPlugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return;

    final payload = details!.notificationResponse?.payload;
    if (payload == null || payload.isEmpty) return;

    final decoded = jsonDecode(payload);
    if (decoded is Map) {
      _pendingTapData =
          decoded.map((key, value) => MapEntry(key.toString(), value));
    }
  } catch (_) {}
}

/// Dipanggil setelah user benar-benar login & navigator siap, supaya tap
/// notifikasi saat app ditutup tidak hilang karena navigator belum dibuat.
void handlePendingTap() {
  final data = _pendingTapData;
  if (data == null) return;
  _pendingTapData = null;
  _handleTapData(data);
}

Future<void> registerTokenToBackend({String? token}) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if ((prefs.getString('auth_token') ?? '').isEmpty) {
      return;
    }

    final fcmToken = token ?? await FirebaseMessaging.instance.getToken();
    if (fcmToken == null || fcmToken.isEmpty) {
      return;
    }

    await ApiClient.post('/notifikasi/register_token.php', {
      'token': fcmToken,
      'platform': kIsWeb ? 'web' : 'android',
    });
  } catch (e) {
    debugPrint('Gagal mendaftarkan token FCM: $e');
  }
}

Future<void> unregisterTokenFromBackend() async {
  try {
    final fcmToken = await FirebaseMessaging.instance.getToken();
    if (fcmToken == null || fcmToken.isEmpty) {
      return;
    }

    await ApiClient.post('/notifikasi/unregister_token.php', {
      'token': fcmToken,
    });
  } catch (e) {
    debugPrint('Gagal menghapus token FCM: $e');
  }
}

Future<void> showLocalNotification(RemoteMessage message) async {
  if (kIsWeb) return;

  final title = message.notification?.title ??
      message.data['title'] ??
      'Penugasan Baru';
  final body = message.notification?.body ??
      message.data['body'] ??
      'Ada tugas baru untuk kamu';
  final id = (message.messageId?.hashCode ?? message.hashCode) & 0x7fffffff;
  final isPenugasan = message.data['show_popup'] == 'true';

  await flutterLocalNotificationsPlugin.show(
    id,
    title,
    body,
    NotificationDetails(
      android: AndroidNotificationDetails(
        'penugasan_channel',
        'Penugasan Driver',
        channelDescription: 'Notifikasi perintah penugasan untuk driver',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        fullScreenIntent: isPenugasan,
        category: isPenugasan
            ? AndroidNotificationCategory.call
            : AndroidNotificationCategory.message,
        visibility: NotificationVisibility.public,
      ),
    ),
    payload: jsonEncode(message.data),
  );
}

Future<bool> _isPenugasanConfirmed(int penugasanId) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final driverId = prefs.getInt('user_id');
    if (driverId == null) return false;
    final key = 'penugasan_dikonfirmasi_$driverId';
    final ids = prefs.getStringList(key) ?? const <String>[];
    return ids.contains(penugasanId.toString());
  } catch (_) {
    return false;
  }
}

Future<void> showPenugasanOverlay(RemoteMessage message) async {
  final data = message.data;
  final penugasanId = int.tryParse('${data['penugasan_id'] ?? ''}');

  if (penugasanId == null || penugasanId <= 0) return;
  if (data['show_popup'] != 'true') return;
  if (await _isPenugasanConfirmed(penugasanId)) return;

  _showPenugasanOverlayData(data, penugasanId);
}

void _showPenugasanOverlayData(Map<String, dynamic> data, int penugasanId) {
  final overlayState = navigatorKey.currentState?.overlay;
  if (overlayState == null) return;

  final kodeRequest = data['kode_request'] ?? '-';
  final rawTitikJemput = data['titik_jemput']?.toString().trim() ?? '';
  final titikJemput = rawTitikJemput.isEmpty
      ? 'Titik jemput belum dicantumkan'
      : rawTitikJemput;
  final tujuanAkhir = data['tujuan_akhir'] ?? data['tempat_tujuan'] ?? '-';
  final jadwal = data['jadwal'] ?? '-';
  final urgent = data['urgent'] == 'true';

  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => PenugasanOverlayCard(
      kodeRequest: kodeRequest,
      titikJemput: titikJemput,
      tujuanAkhir: tujuanAkhir,
      jadwal: jadwal,
      urgent: urgent,
      onDismiss: () => entry.remove(),
      onTerima: () async {
        entry.remove();
        await _markPenugasanConfirmed(penugasanId);
        navigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) => PenugasanDetailScreen(id: penugasanId),
          ),
        );
      },
    ),
  );

  overlayState.insert(entry);
}

Future<void> _markPenugasanConfirmed(int penugasanId) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final driverId = prefs.getInt('user_id');
    if (driverId == null) return;

    final key = 'penugasan_dikonfirmasi_$driverId';
    final ids = prefs.getStringList(key) ?? [];
    final id = penugasanId.toString();
    if (ids.contains(id)) return;

    ids.add(id);
    await prefs.setStringList(key, ids);
  } catch (_) {}
}

Future<void> _handleTapData(Map<String, dynamic> data) async {
  final penugasanId = int.tryParse('${data['penugasan_id'] ?? ''}');

  if (penugasanId != null && penugasanId > 0) {
    if (data['show_popup'] == 'true') {
      if (!await _isPenugasanConfirmed(penugasanId)) {
        _showPenugasanOverlayData(data, penugasanId);
      }
    } else {
      navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => PenugasanDetailScreen(id: penugasanId),
        ),
      );
    }
    return;
  }

  if (data['tipe'] == 'kegiatan_baru') {
    navigatorKey.currentState?.push(
      MaterialPageRoute(builder: (_) => const KegiatanScreen()),
    );
  }
}

void _handleMessageTap(RemoteMessage message) {
  unawaited(_handleTapData(message.data));
}
