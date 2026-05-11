// lib/services/background_service.dart
import 'dart:async';
import 'dart:ui';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_background_service_android/flutter_background_service_android.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart' hide Message;
import 'package:shared_preferences/shared_preferences.dart';
import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/lan_service.dart';
import '../services/notification_service.dart';

const _notifChannelId = 'lc_foreground';
const _notifChannelName = 'LocalChat Running';
const _notifId = 1001;

Future<void> initBackgroundService() async {
  if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;

  final service = FlutterBackgroundService();
  const channel = AndroidNotificationChannel(_notifChannelId, _notifChannelName,
      importance: Importance.low, playSound: false, enableVibration: false);
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(channel);

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onServiceStart, autoStart: true, isForegroundMode: true,
      notificationChannelId: _notifChannelId,
      initialNotificationTitle: 'LocalChat',
      initialNotificationContent: 'Listening for messages…',
      foregroundServiceNotificationId: _notifId,
    ),
    iosConfiguration: IosConfiguration(
      autoStart: true, onForeground: onServiceStart, onBackground: onIosBackground),
  );
  await service.startService();
}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async => true;

@pragma('vm:entry-point')
void onServiceStart(ServiceInstance service) async {
  DartPluginRegistrant.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final localId = prefs.getString('local_id') ?? 'unknown';
  final localName = prefs.getString('local_name') ?? 'LocalChat';

  await NotificationService.instance.init();
  final db = DBHelper.instance;
  final lan = LanService.instance;

  if (service is AndroidServiceInstance) {
    service.setForegroundNotificationInfo(title: 'LocalChat', content: 'Running in background…');
  }

  lan.onPacketReceived = (packet, fromIp) async {
    if (packet.type != 'MSG' || packet.messageId == null || packet.text == null) return;
    var contact = await db.getContactById(packet.senderId);
    if (contact == null) {
      contact = Contact(id: packet.senderId, name: packet.senderName, ip: fromIp,
          avatarColor: 0xFF00A884, isOnline: true, createdAt: DateTime.now());
      await db.upsertContact(contact);
    }
    final convId = await db.ensureConversation(packet.senderId);
    final message = Message(id: packet.messageId!, conversationId: convId,
        senderId: packet.senderId, text: packet.text!,
        timestamp: DateTime.now(), status: MessageStatus.delivered, isMe: false);
    await db.insertMessage(message);
    await db.updateConversationLastMessage(convId, message.text, message.timestamp.millisecondsSinceEpoch);
    await db.incrementUnread(convId);
    await NotificationService.instance.showMessage(
        senderName: packet.senderName, message: packet.text!, conversationId: convId);
    lan.sendPacket(fromIp, Packet(type: 'ACK_DELIVERED', senderId: localId,
        senderName: localName, messageId: packet.messageId));
  };

  await lan.start(localId, localName);
  service.on('stop').listen((_) async { await lan.stop(); service.stopSelf(); });
  Timer.periodic(const Duration(seconds: 30), (_) {
    if (service is AndroidServiceInstance) {
      service.setForegroundNotificationInfo(title: 'LocalChat', content: 'Listening for messages…');
    }
  });
}