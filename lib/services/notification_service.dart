// lib/services/notification_service.dart
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static bool get _supported =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS || Platform.isMacOS || Platform.isLinux);

  Future<void> init() async {
    if (_initialized || !_supported) return;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    const macos = DarwinInitializationSettings();
    const linux = LinuxInitializationSettings(defaultActionName: 'Open chat');
    await _plugin.initialize(const InitializationSettings(
        android: android, iOS: ios, macOS: macos, linux: linux));
    _initialized = true;
  }

  Future<void> showMessage({
    required String senderName,
    required String message,
    required String conversationId,
  }) async {
    if (!_supported) return;
    await init();
    const androidDetails = AndroidNotificationDetails('messages', 'Messages',
        channelDescription: 'Incoming chat messages',
        importance: Importance.high, priority: Priority.high,
        playSound: true, enableVibration: true);
    const darwinDetails = DarwinNotificationDetails();
    const linuxDetails = LinuxNotificationDetails();
    await _plugin.show(
      conversationId.hashCode, senderName, message,
      const NotificationDetails(android: androidDetails, iOS: darwinDetails,
          macOS: darwinDetails, linux: linuxDetails),
      payload: conversationId,
    );
  }

  Future<void> cancelConversation(String conversationId) async {
    if (!_supported) return;
    await _plugin.cancel(conversationId.hashCode);
  }
}