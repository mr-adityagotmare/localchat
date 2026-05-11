// lib/screens/conversations_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/chat_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import 'chat_screen.dart';
import 'discover_screen.dart';
import 'bluetooth_screen.dart';
import 'dart:io';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChatProvider>();

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: _buildAppBar(provider),
      body: TabBarView(
        controller: _tabs,
        children: [
          _ChatsTab(provider: provider),
          _NearbyTab(provider: provider),
        ],
      ),
      floatingActionButton: _buildFab(context),
    );
  }

  PreferredSizeWidget _buildAppBar(ChatProvider provider) {
    return AppBar(
      backgroundColor: AppTheme.surface,
      title: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppTheme.accent, AppTheme.accentDim],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(Icons.wifi_tethering_rounded,
                size: 18, color: Colors.black),
          ),
          const SizedBox(width: 10),
          const Text(
            'LocalChat',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: AppTheme.textPrimary,
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
      actions: [
                if (Platform.isAndroid)
                  IconButton(
                    icon: const Icon(Icons.bluetooth_rounded, color: AppTheme.accent),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const BluetoothScreen()),
                      );
                    },
                    tooltip: 'Bluetooth',
                  ),
        IconButton(
          icon: const Icon(Icons.more_vert_rounded, color: AppTheme.textSecondary),
          onPressed: () => _showMenu(context, provider),
        ),
      ],
      bottom: TabBar(
        controller: _tabs,
        indicatorColor: AppTheme.accent,
        indicatorWeight: 2,
        labelColor: AppTheme.accent,
        unselectedLabelColor: AppTheme.textSecondary,
        labelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 13,
          letterSpacing: 0.5,
        ),
        tabs: [
          const Tab(text: 'CHATS'),
          Tab(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('NEARBY'),
                if (provider.nearbyPeers.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: AppTheme.accent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${provider.nearbyPeers.length}',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Colors.black,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFab(BuildContext context) {
    return FloatingActionButton(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const DiscoverScreen()),
      ),
      backgroundColor: AppTheme.accent,
      child: const Icon(Icons.search_rounded, color: Colors.black),
    );
  }

  void _showMenu(BuildContext context, ChatProvider provider) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _SettingsSheet(provider: provider),
    );
  }
}

// ─── CHATS TAB ────────────────────────────────────────────────────────────────

class _ChatsTab extends StatelessWidget {
  final ChatProvider provider;

  const _ChatsTab({required this.provider});

  @override
  Widget build(BuildContext context) {
    if (provider.conversations.isEmpty) {
      return _EmptyState(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'No conversations yet',
        subtitle: 'Discover nearby devices to start chatting',
      );
    }

    return ListView.separated(
      itemCount: provider.conversations.length,
      separatorBuilder: (_, __) => const Divider(
          height: 0, color: AppTheme.border, indent: 72),
      itemBuilder: (ctx, i) {
        final conv = provider.conversations[i];
        return _ConversationTile(conversation: conv)
            .animate(delay: Duration(milliseconds: i * 40))
            .fadeIn()
            .slideX(begin: 0.05);
      },
    );
  }
}

// ─── CONVERSATION TILE ────────────────────────────────────────────────────────

class _ConversationTile extends StatelessWidget {
  final Conversation conversation;

  const _ConversationTile({required this.conversation});

  @override
  Widget build(BuildContext context) {
    final contact = conversation.contact;

    return InkWell(
      onTap: () async {
        final provider = context.read<ChatProvider>();
        final type = contact?.bluetoothAddress != null
            ? ConnectionType.bluetooth
            : ConnectionType.lan;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatScreen(
              conversationId: conversation.id,
              contactId: conversation.contactId,
              contactName: contact?.name ?? 'Unknown',
              connectionType: type,
            ),
          ),
        );
        await provider.markConversationRead(
            conversation.id, conversation.contactId);
      },
      onLongPress: () => _showDeleteDialog(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            if (contact != null)
              ContactAvatar(contact: contact, radius: 26)
            else
              _fallbackAvatar(),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          contact?.name ?? 'Unknown',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textPrimary,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (conversation.lastMessageTime != null)
                        TimeLabel(
                          time: conversation.lastMessageTime!,
                          showDate: true,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          conversation.lastMessage ?? '',
                          style: TextStyle(
                            fontSize: 13,
                            color: conversation.unreadCount > 0
                                ? AppTheme.textPrimary
                                : AppTheme.textSecondary,
                            fontWeight: conversation.unreadCount > 0
                                ? FontWeight.w500
                                : FontWeight.normal,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                      if (conversation.unreadCount > 0)
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppTheme.unread,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${conversation.unreadCount}',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.black,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fallbackAvatar() {
    return CircleAvatar(
      radius: 26,
      backgroundColor: AppTheme.surfaceHigh,
      child: const Icon(Icons.person_rounded, color: AppTheme.textSecondary),
    );
  }

  void _showDeleteDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppTheme.surfaceElevated,
        title: const Text('Delete conversation?',
            style: TextStyle(color: AppTheme.textPrimary)),
        content: const Text('This will delete all messages.',
            style: TextStyle(color: AppTheme.textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              context.read<ChatProvider>().deleteConversation(conversation.id);
              Navigator.pop(context);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

// ─── NEARBY TAB ───────────────────────────────────────────────────────────────

class _NearbyTab extends StatelessWidget {
  final ChatProvider provider;

  const _NearbyTab({required this.provider});

  @override
  Widget build(BuildContext context) {
    if (provider.nearbyPeers.isEmpty) {
      return _EmptyState(
        icon: Icons.wifi_find_rounded,
        title: 'Searching for devices…',
        subtitle: 'Make sure other devices have LocalChat open',
        loading: true,
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: provider.nearbyPeers.length,
      separatorBuilder: (_, __) =>
          const Divider(height: 0, color: AppTheme.border, indent: 72),
      itemBuilder: (ctx, i) {
        final peer = provider.nearbyPeers[i];
        return ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: ContactAvatar(contact: peer, radius: 26),
          title: Text(peer.name,
              style: const TextStyle(
                  color: AppTheme.textPrimary, fontWeight: FontWeight.w600)),
          subtitle: Text(
            peer.ip ?? peer.bluetoothAddress ?? '',
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
          ),
          trailing: FilledButton(
            onPressed: () async {
              final convId = await provider.openOrCreateConversation(peer.id);
              if (ctx.mounted) {
                Navigator.push(
                  ctx,
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(
                      conversationId: convId,
                      contactId: peer.id,
                      contactName: peer.name,
                      connectionType: ConnectionType.lan,
                    ),
                  ),
                );
              }
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.accent,
              foregroundColor: Colors.black,
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
              minimumSize: const Size(0, 34),
            ),
            child: const Text('Chat', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        )
            .animate(delay: Duration(milliseconds: i * 50))
            .fadeIn()
            .slideX(begin: 0.05);
      },
    );
  }
}

// ─── EMPTY STATE ─────────────────────────────────────────────────────────────

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool loading;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppTheme.accentGlow,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 36, color: AppTheme.accent),
            )
                .animate(onPlay: (c) => c.repeat())
                .shimmer(duration: 2.seconds, color: AppTheme.accentGlow),
            const SizedBox(height: 20),
            Text(title,
                style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: AppTheme.textSecondary, fontSize: 14)),
            if (loading) ...[
              const SizedBox(height: 20),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppTheme.accent,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ─── SETTINGS SHEET ──────────────────────────────────────────────────────────

class _SettingsSheet extends StatefulWidget {
  final ChatProvider provider;
  const _SettingsSheet({required this.provider});

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  late TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.provider.localName);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
          24, 20, 24, MediaQuery.of(context).viewInsets.bottom + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Settings',
              style: TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 20),
          const Text('Your display name',
              style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
          const SizedBox(height: 8),
          TextField(
            controller: _ctrl,
            style: const TextStyle(color: AppTheme.textPrimary),
            decoration: InputDecoration(
              filled: true,
              fillColor: AppTheme.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppTheme.accent),
              ),
              hintText: 'Enter name...',
              hintStyle:
                  const TextStyle(color: AppTheme.textMuted),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                widget.provider.setLocalName(_ctrl.text.trim());
                Navigator.pop(context);
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.accent,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Save',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }
}