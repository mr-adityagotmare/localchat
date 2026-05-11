// lib/database/db_helper.dart
import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/models.dart';

class DBHelper {
  DBHelper._();
  static final DBHelper instance = DBHelper._();
  static Database? _db;

  Future<Database> get database async {
    _db ??= await _initDb();
    return _db!;
  }

  Future<Database> _initDb() async {
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final path = join(await getDatabasesPath(), 'localchat.db');
    return openDatabase(path, version: 1, onCreate: _onCreate);
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE contacts (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        ip TEXT,
        bluetooth_address TEXT,
        avatar_color INTEGER NOT NULL DEFAULT 4278226052,
        is_online INTEGER NOT NULL DEFAULT 0,
        last_seen INTEGER,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE conversations (
        id TEXT PRIMARY KEY,
        contact_id TEXT NOT NULL,
        last_message TEXT,
        last_message_time INTEGER,
        unread_count INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (contact_id) REFERENCES contacts(id)
      )
    ''');
    await db.execute('''
      CREATE TABLE messages (
        id TEXT PRIMARY KEY,
        conversation_id TEXT NOT NULL,
        sender_id TEXT NOT NULL,
        text TEXT NOT NULL,
        timestamp INTEGER NOT NULL,
        status INTEGER NOT NULL DEFAULT 0,
        is_me INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (conversation_id) REFERENCES conversations(id)
      )
    ''');
    await db.execute('CREATE INDEX idx_messages_conv ON messages(conversation_id)');
    await db.execute('CREATE INDEX idx_conv_contact ON conversations(contact_id)');
  }

  // CONTACTS
  Future<void> upsertContact(Contact c) async {
    final db = await database;
    await db.insert('contacts', c.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Contact>> getAllContacts() async {
    final db = await database;
    final rows = await db.query('contacts', orderBy: 'name ASC');
    return rows.map(Contact.fromMap).toList();
  }

  Future<Contact?> getContactById(String id) async {
    final db = await database;
    final rows = await db.query('contacts', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Contact.fromMap(rows.first);
  }

  Future<void> setContactOnline(String id, bool online) async {
    final db = await database;
    await db.update(
      'contacts',
      {'is_online': online ? 1 : 0, 'last_seen': online ? null : DateTime.now().millisecondsSinceEpoch},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // CONVERSATIONS
  Future<Conversation?> getConversationByContactId(String contactId) async {
    final db = await database;
    final rows = await db.query('conversations', where: 'contact_id = ?', whereArgs: [contactId]);
    if (rows.isEmpty) return null;
    final contact = await getContactById(contactId);
    return Conversation.fromMap(rows.first, contact);
  }

  Future<String> ensureConversation(String contactId) async {
    final existing = await getConversationByContactId(contactId);
    if (existing != null) return existing.id;
    final id = 'conv_$contactId';
    final db = await database;
    await db.insert('conversations', {'id': id, 'contact_id': contactId, 'unread_count': 0});
    return id;
  }

  Future<List<Conversation>> getAllConversations() async {
    final db = await database;
    final rows = await db.query('conversations', orderBy: 'last_message_time DESC');
    final List<Conversation> result = [];
    for (final row in rows) {
      final contact = await getContactById(row['contact_id'] as String);
      result.add(Conversation.fromMap(row, contact));
    }
    return result;
  }

  Future<void> updateConversationLastMessage(String convId, String text, int timestamp) async {
    final db = await database;
    await db.update('conversations', {'last_message': text, 'last_message_time': timestamp},
        where: 'id = ?', whereArgs: [convId]);
  }

  Future<void> incrementUnread(String convId) async {
    final db = await database;
    await db.rawUpdate('UPDATE conversations SET unread_count = unread_count + 1 WHERE id = ?', [convId]);
  }

  Future<void> clearUnread(String convId) async {
    final db = await database;
    await db.update('conversations', {'unread_count': 0}, where: 'id = ?', whereArgs: [convId]);
  }

  // MESSAGES
  Future<void> insertMessage(Message m) async {
    final db = await database;
    await db.insert('messages', m.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Message>> getMessages(String convId) async {
    final db = await database;
    final rows = await db.query('messages',
        where: 'conversation_id = ?', whereArgs: [convId], orderBy: 'timestamp ASC');
    return rows.map(Message.fromMap).toList();
  }

  Future<void> updateMessageStatus(String messageId, MessageStatus status) async {
    final db = await database;
    await db.update('messages', {'status': status.index}, where: 'id = ?', whereArgs: [messageId]);
  }

  Future<void> markAllMessagesRead(String convId) async {
    final db = await database;
    await db.update(
      'messages',
      {'status': MessageStatus.read.index},
      where: 'conversation_id = ? AND is_me = 1 AND status < ?',
      whereArgs: [convId, MessageStatus.read.index],
    );
  }

  Future<void> deleteConversation(String convId) async {
    final db = await database;
    await db.delete('messages', where: 'conversation_id = ?', whereArgs: [convId]);
    await db.delete('conversations', where: 'id = ?', whereArgs: [convId]);
  }
}