// lib/core/services/fcm_service.dart
//
// Quản lý toàn bộ FCM:
//   1. Xin quyền notification (lần đầu mở app)
//   2. Lấy FCM token → lưu vào users/{uid}/fcmToken
//   3. Lắng nghe push khi app foreground / background / terminated
//
// Cách dùng: gọi FcmService.init(uid) sau khi user đăng nhập thành công.

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

// ── Background message handler (top-level, bắt buộc) ─────────
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // App đang tắt / nền — Flutter chưa init đầy đủ, chỉ log thôi
  debugPrint('[FCM] Background message: ${message.messageId}');
}

class FcmService {
  FcmService._();

  static final _fcm   = FirebaseMessaging.instance;
  static final _local = FlutterLocalNotificationsPlugin();

  // Android notification channel
  static const _channel = AndroidNotificationChannel(
    'edu_app_high',           // id
    'EduApp Thông báo',       // name
    description: 'Thông báo lớp học, thanh toán và hệ thống',
    importance: Importance.high,
  );

  /// Gọi 1 lần sau khi Firebase.initializeApp() trong main()
  static Future<void> setup() async {
    // Đăng ký background handler
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

    // Tạo Android channel
    await _local
        .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);

    // Khởi tạo flutter_local_notifications
    await _local.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS:     DarwinInitializationSettings(),
      ),
    );

    // Lắng nghe push khi app đang FOREGROUND (FCM không tự hiện banner)
    FirebaseMessaging.onMessage.listen(_showLocalNotification);
  }

  /// Gọi sau khi user đăng nhập thành công (có uid)
  static Future<void> init(String uid) async {
    // 1. Xin quyền — iOS hiện dialog, Android 13+ hiện dialog
    final settings = await _fcm.requestPermission(
      alert:       true,
      badge:       true,
      sound:       true,
      provisional: false, // false = hỏi rõ ràng, không im lặng
    );

    debugPrint('[FCM] Permission: ${settings.authorizationStatus}');

    if (settings.authorizationStatus == AuthorizationStatus.denied) {
      debugPrint('[FCM] User từ chối notification');
      return;
    }

    // 2. Lấy token
    final token = await _fcm.getToken();
    if (token == null) return;
    debugPrint('[FCM] Token: $token');

    // 3. Lưu token vào Firestore
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .update({'fcmToken': token});

    // 4. Lắng nghe token refresh (token có thể thay đổi)
    _fcm.onTokenRefresh.listen((newToken) async {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .update({'fcmToken': newToken});
      debugPrint('[FCM] Token refreshed');
    });
  }

  /// Xoá token khi logout (không nhận push nữa)
  static Future<void> clearToken(String uid) async {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .update({'fcmToken': FieldValue.delete()});
    await _fcm.deleteToken();
    debugPrint('[FCM] Token cleared');
  }

  // ── Private ───────────────────────────────────────────────
  static void _showLocalNotification(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null) return;

    _local.show(
      notification.hashCode,
      notification.title,
      notification.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority:   Priority.high,
          icon:       '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(),
      ),
    );
  }
}