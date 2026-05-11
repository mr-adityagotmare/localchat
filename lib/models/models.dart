// lib/models/models.dart
import 'dart:ui';

enum MessageStatus { sending, sent, delivered, read }
enum ConnectionType { lan, bluetooth }

class Contact {
  final String id;
  final String name;
  final String? ip;
  final String? bluetoothAddress;
  final int avatarColor;
  bool isOnline;
  final DateTime? lastSeen;
  final DateTime createdAt;

  Contact({
    required this.id,
    required this.name,
    this.ip,
    this.bluetoothAddress,
    this.avatarColor = 0xFF00A884,
    this.isOnline = false,
    this.lastSeen,
    required this.createdAt,
  });

  String get initials {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : '?';
  }

  Color get color => Color(avatarColor);

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'ip': ip,
        'bluetooth_address': bluetoothAddress,
        'avatar_color': avatarColor,
        'is_online': isOnline ? 1 : 0,
        'last_seen': lastSeen?.millisecondsSinceEpoch,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  static Contact fromMap(Map<String, dynamic> m) => Contact(
        id: m['id'] as String,
        name: m['name'] as String,
        ip: m['ip'] as String?,
        bluetoothAddress: m['bluetooth_address'] as String?,
        avatarColor: m['avatar_color'] as int? ?? 0xFF00A884,
        isOnline: (m['is_online'] as int? ?? 0) == 1,
        lastSeen: m['last_seen'] != null
            ? DateTime.fromMillisecondsSinceEpoch(m['last_seen'] as int)
            : null,
        createdAt:
            DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );

  Contact copyWith({
    bool? isOnline,
    String? ip,
    String? bluetoothAddress,
    DateTime? lastSeen,
  }) =>
      Contact(
        id: id,
        name: name,
        ip: ip ?? this.ip,
        bluetoothAddress: bluetoothAddress ?? this.bluetoothAddress,
        avatarColor: avatarColor,
        isOnline: isOnline ?? this.isOnline,
        lastSeen: lastSeen ?? this.lastSeen,
        createdAt: createdAt,
      );
}

class Conversation {
  final String id;
  final String contactId;
  final Contact? contact;
  final String? lastMessage;
  final DateTime? lastMessageTime;
  int unreadCount;

  Conversation({
    required this.id,
    required this.contactId,
    this.contact,
    this.lastMessage,
    this.lastMessageTime,
    this.unreadCount = 0,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'contact_id': contactId,
        'last_message': lastMessage,
        'last_message_time': lastMessageTime?.millisecondsSinceEpoch,
        'unread_count': unreadCount,
      };

  static Conversation fromMap(Map<String, dynamic> m, Contact? contact) =>
      Conversation(
        id: m['id'] as String,
        contactId: m['contact_id'] as String,
        contact: contact,
        lastMessage: m['last_message'] as String?,
        lastMessageTime: m['last_message_time'] != null
            ? DateTime.fromMillisecondsSinceEpoch(
                m['last_message_time'] as int)
            : null,
        unreadCount: m['unread_count'] as int? ?? 0,
      );
}

class Message {
  final String id;
  final String conversationId;
  final String senderId;
  final String text;
  final DateTime timestamp;
  MessageStatus status;
  final bool isMe;

  Message({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.text,
    required this.timestamp,
    this.status = MessageStatus.sending,
    required this.isMe,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'conversation_id': conversationId,
        'sender_id': senderId,
        'text': text,
        'timestamp': timestamp.millisecondsSinceEpoch,
        'status': status.index,
        'is_me': isMe ? 1 : 0,
      };

  static Message fromMap(Map<String, dynamic> m) => Message(
        id: m['id'] as String,
        conversationId: m['conversation_id'] as String,
        senderId: m['sender_id'] as String,
        text: m['text'] as String,
        timestamp:
            DateTime.fromMillisecondsSinceEpoch(m['timestamp'] as int),
        status: MessageStatus.values[m['status'] as int? ?? 0],
        isMe: (m['is_me'] as int? ?? 0) == 1,
      );

  Message copyWith({MessageStatus? status}) => Message(
        id: id,
        conversationId: conversationId,
        senderId: senderId,
        text: text,
        timestamp: timestamp,
        status: status ?? this.status,
        isMe: isMe,
      );
}

class Packet {
  final String type; // MSG | ACK_DELIVERED | ACK_READ | PRESENCE
  final String senderId;
  final String senderName;
  final String? messageId;
  final String? conversationId;
  final String? text;
  final bool? isOnline;

  Packet({
    required this.type,
    required this.senderId,
    required this.senderName,
    this.messageId,
    this.conversationId,
    this.text,
    this.isOnline,
  });

  Map<String, dynamic> toJson() => {
        'type': type,
        'sender_id': senderId,
        'sender_name': senderName,
        if (messageId != null) 'message_id': messageId,
        if (conversationId != null) 'conv_id': conversationId,
        if (text != null) 'text': text,
        if (isOnline != null) 'online': isOnline,
      };

  static Packet fromJson(Map<String, dynamic> j) => Packet(
        type: j['type'] as String,
        senderId: j['sender_id'] as String,
        senderName: j['sender_name'] as String,
        messageId: j['message_id'] as String?,
        conversationId: j['conv_id'] as String?,
        text: j['text'] as String?,
        isOnline: j['online'] as bool?,
      );
}