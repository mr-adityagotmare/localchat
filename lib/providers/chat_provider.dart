// lib/providers/chat_provider.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:collection/collection.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../database/db_helper.dart';
import '../models/models.dart';
import '../services/lan_service.dart';
import '../services/bluetooth_service.dart';
import '../services/notification_service.dart';

class ChatProvider extends ChangeNotifier {
  final _db = DBHelper.instance;
  final _lan = LanService.instance;
  final _bt = BtService.instance;
  final _notify = NotificationService.instance;
  final _uuid = const Uuid();

  String? _localId;
  String? _localName;
  String? get localId => _localId;
  String? get localName => _localName;

  List<Conversation> conversations = [];
  List<Contact> nearbyPeers = [];
  String? activeConversationId;
  bool isInitialized = false;

Future<void> init() async {
  try {
    print("INIT START");

    final prefs = await SharedPreferences.getInstance();

    _localId = prefs.getString('local_id') ?? _uuid.v4();
    _localName = prefs.getString('local_name') ?? 'Me';

    await prefs.setString('local_id', _localId!);

    print("PREFS DONE");

    try {
      await _notify.init();
      print("NOTIFICATION OK");
    } catch (e) {
      print("NOTIFICATION ERROR: $e");
    }

    await _loadConversations();

    print("DB OK");

    _setupLan();

    print("LAN SETUP OK");

    _setupBluetooth();

    print("BT SETUP OK");

    try {
      await _lan.start(_localId!, _localName!);
      print("LAN STARTED");
    } catch (e) {
      print("LAN START ERROR: $e");
    }

    isInitialized = true;

    notifyListeners();

    print("INIT COMPLETE");
  } catch (e, s) {
    print("INIT FAILED: $e");
    print(s);

    isInitialized = true;

    notifyListeners();
  }
}

  Future<void> setLocalName(String name) async {
    _localName = name;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('local_name', name);
    notifyListeners();
  }

  Future<void> _loadConversations() async {
    conversations = await _db.getAllConversations();
    notifyListeners();
  }

  void _setupLan() {
    _lan.onPeerDiscovered = (ip, peerId, peerName) async {
      await _lan.connectToPeer(ip);
      final existing = await _db.getContactById(peerId);
      if (existing == null) {
        await _db.upsertContact(Contact(id: peerId, name: peerName, ip: ip,
            avatarColor: _randomColor(peerName), isOnline: true, createdAt: DateTime.now()));
      } else {
        await _db.upsertContact(existing.copyWith(ip: ip, isOnline: true));
      }
      final convExists = await _db.getConversationByContactId(peerId);
      if (convExists == null) {
        final contact = await _db.getContactById(peerId);
        if (contact != null && !nearbyPeers.any((p) => p.id == peerId)) {
          nearbyPeers.add(contact);
          notifyListeners();
        }
      }
      await _refreshConversationContact(peerId, isOnline: true);
    };

    _lan.onPeerDisconnected = (ip) async {
      final contacts = await _db.getAllContacts();
      final contact = contacts.firstWhereOrNull((c) => c.ip == ip);
      if (contact != null) {
        await _db.setContactOnline(contact.id, false);
        await _refreshConversationContact(contact.id, isOnline: false);
      }
    };

    _lan.onPacketReceived = (packet, fromIp) async =>
        await _handlePacket(packet, fromIp, ConnectionType.lan);
  }

  void _setupBluetooth() {
    _bt.onPacketReceived = (packet) async =>
        await _handlePacket(packet, null, ConnectionType.bluetooth);

    _bt.onDisconnected = () async {
      if (_bt.connectedAddress != null) {
        final contacts = await _db.getAllContacts();
        final contact =
            contacts.firstWhereOrNull((c) => c.bluetoothAddress == _bt.connectedAddress);
        if (contact != null) {
          await _db.setContactOnline(contact.id, false);
          await _refreshConversationContact(contact.id, isOnline: false);
        }
      }
    };
  }

  Future<void> connectBluetooth(String address, String deviceName) async {
    final success = await _bt.connect(address, deviceName);
    if (!success) return;
    final id = 'bt_$address'.replaceAll(':', '');
    final existing = await _db.getContactById(id);
    if (existing == null) {
      await _db.upsertContact(Contact(id: id, name: deviceName,
          bluetoothAddress: address, avatarColor: _randomColor(deviceName),
          isOnline: true, createdAt: DateTime.now()));
    } else {
      await _db.upsertContact(existing.copyWith(bluetoothAddress: address, isOnline: true));
    }
    await _db.ensureConversation(id);
    await _loadConversations();
    notifyListeners();
  }

  Future<void> _handlePacket(Packet packet, String? fromIp, ConnectionType type) async {
    switch (packet.type) {
      case 'MSG': await _handleIncomingMessage(packet, fromIp, type); break;
      case 'ACK_DELIVERED':
        if (packet.messageId != null) {
          await _db.updateMessageStatus(packet.messageId!, MessageStatus.delivered);
          notifyListeners();
        }
        break;
      case 'ACK_READ':
        if (packet.messageId != null) {
          await _db.updateMessageStatus(packet.messageId!, MessageStatus.read);
          notifyListeners();
        }
        break;
      case 'PRESENCE':
        final isOnline = packet.isOnline ?? true;
        await _db.setContactOnline(packet.senderId, isOnline);
        await _refreshConversationContact(packet.senderId, isOnline: isOnline);
        break;
    }
  }

  Future<void> _handleIncomingMessage(
      Packet packet, String? fromIp, ConnectionType type) async {
    if (packet.messageId == null || packet.text == null) return;
    var contact = await _db.getContactById(packet.senderId);
    if (contact == null) {
      contact = Contact(id: packet.senderId, name: packet.senderName, ip: fromIp,
          avatarColor: _randomColor(packet.senderName), isOnline: true,
          createdAt: DateTime.now());
      await _db.upsertContact(contact);
    }
    final convId = await _db.ensureConversation(packet.senderId);
    final message = Message(id: packet.messageId!, conversationId: convId,
        senderId: packet.senderId, text: packet.text!, timestamp: DateTime.now(),
        status: MessageStatus.delivered, isMe: false);
    await _db.insertMessage(message);
    await _db.updateConversationLastMessage(
        convId, message.text, message.timestamp.millisecondsSinceEpoch);

    final ack = Packet(type: 'ACK_DELIVERED', senderId: _localId!,
        senderName: _localName!, messageId: packet.messageId);
    if (type == ConnectionType.lan && fromIp != null) {
      _lan.sendPacket(fromIp, ack);
    } else if (type == ConnectionType.bluetooth) {
      _bt.sendPacket(ack);
    }

    if (activeConversationId != convId) {
      await _db.incrementUnread(convId);
      await _notify.showMessage(senderName: packet.senderName,
          message: packet.text!, conversationId: convId);
    } else {
      await sendReadAck(convId, packet.senderId, packet.messageId!, type, fromIp);
    }
    await _loadConversations();
  }

  Future<Message?> sendMessage(String conversationId, String contactId,
      String text, ConnectionType type) async {
    final contact = await _db.getContactById(contactId);
    if (contact == null) return null;

    final msgId = _uuid.v4();
    final message = Message(id: msgId, conversationId: conversationId,
        senderId: _localId!, text: text, timestamp: DateTime.now(),
        status: MessageStatus.sending, isMe: true);
    await _db.insertMessage(message);
    await _db.updateConversationLastMessage(
        conversationId, text, message.timestamp.millisecondsSinceEpoch);

    final packet = Packet(type: 'MSG', senderId: _localId!, senderName: _localName!,
        messageId: msgId, conversationId: conversationId, text: text);

    bool sent = false;
    if (type == ConnectionType.lan && contact.ip != null) {
      if (!_lan.connectedIps.contains(contact.ip)) {
        sent = await _lan.connectToPeer(contact.ip!);
      } else { sent = true; }
      if (sent) _lan.sendPacket(contact.ip!, packet);
    } else if (type == ConnectionType.bluetooth) {
      _bt.sendPacket(packet);
      sent = _bt.isConnected;
    }

    final finalStatus = sent ? MessageStatus.sent : MessageStatus.sending;
    await _db.updateMessageStatus(msgId, finalStatus);
    await _loadConversations();
    return message.copyWith(status: finalStatus);
  }

  Future<void> sendReadAck(String convId, String contactId,
      String messageId, ConnectionType type, String? ip) async {
    final ack = Packet(type: 'ACK_READ', senderId: _localId!,
        senderName: _localName!, messageId: messageId);
    if (type == ConnectionType.lan && ip != null) {
      _lan.sendPacket(ip, ack);
    } else if (type == ConnectionType.bluetooth) {
      _bt.sendPacket(ack);
    }
  }

  Future<void> markConversationRead(String convId, String contactId) async {
    await _db.clearUnread(convId);
    await _db.markAllMessagesRead(convId);
    await _notify.cancelConversation(convId);
    await _loadConversations();
  }

  Future<String> openOrCreateConversation(String contactId) async {
    nearbyPeers.removeWhere((p) => p.id == contactId);
    final convId = await _db.ensureConversation(contactId);
    await _loadConversations();
    notifyListeners();
    return convId;
  }

  Future<List<Message>> getMessages(String convId) => _db.getMessages(convId);
  Future<Contact?> getContact(String contactId) => _db.getContactById(contactId);

  Future<void> _refreshConversationContact(String contactId, {required bool isOnline}) async {
    final idx = conversations.indexWhere((c) => c.contactId == contactId);
    if (idx != -1) { conversations[idx].contact?.isOnline = isOnline; notifyListeners(); }
    final pIdx = nearbyPeers.indexWhere((p) => p.id == contactId);
    if (pIdx != -1) { nearbyPeers[pIdx].isOnline = isOnline; notifyListeners(); }
  }

  int _randomColor(String seed) {
    const colors = [0xFF00A884, 0xFF0080FF, 0xFFFF6B35, 0xFF9B59B6,
        0xFFE74C3C, 0xFFF39C12, 0xFF1ABC9C, 0xFF3498DB];
    return colors[seed.hashCode.abs() % colors.length];
  }

  Future<void> deleteConversation(String convId) async {
    await _db.deleteConversation(convId);
    await _loadConversations();
  }
}