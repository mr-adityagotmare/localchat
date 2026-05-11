// lib/screens/discover_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/chat_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';
import 'chat_screen.dart';

class DiscoverScreen extends StatelessWidget {
  const DiscoverScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChatProvider>();
    final all = [
      ...provider.nearbyPeers,
      ...provider.conversations
          .where((c) => c.contact != null)
          .map((c) => c.contact!)
          .toList(),
    ]..sort((a, b) => a.name.compareTo(b.name));

    // Deduplicate
    final seen = <String>{};
    final unique = all.where((c) => seen.add(c.id)).toList();

    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        title: const Text('Discover',
            style: TextStyle(
                color: AppTheme.textPrimary, fontWeight: FontWeight.w800)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: AppTheme.textPrimary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: unique.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 40,
                    height: 40,
                    child:
                        CircularProgressIndicator(color: AppTheme.accent, strokeWidth: 2),
                  ),
                  const SizedBox(height: 16),
                  const Text('Scanning for devices…',
                      style: TextStyle(color: AppTheme.textSecondary)),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: unique.length,
              separatorBuilder: (_, __) =>
                  const Divider(height: 0, color: AppTheme.border, indent: 72),
              itemBuilder: (ctx, i) {
                final contact = unique[i];
                return ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: ContactAvatar(contact: contact, radius: 26),
                  title: Text(contact.name,
                      style: const TextStyle(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.w600)),
                  subtitle: Row(
                    children: [
                      Icon(
                        contact.bluetoothAddress != null
                            ? Icons.bluetooth_rounded
                            : Icons.wifi_rounded,
                        size: 12,
                        color: AppTheme.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        contact.ip ?? contact.bluetoothAddress ?? '',
                        style: const TextStyle(
                            color: AppTheme.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                  trailing: FilledButton(
                    onPressed: () async {
                      final convId = await provider.openOrCreateConversation(
                          contact.id);
                      if (ctx.mounted) {
                        Navigator.pushReplacement(
                          ctx,
                          MaterialPageRoute(
                            builder: (_) => ChatScreen(
                              conversationId: convId,
                              contactId: contact.id,
                              contactName: contact.name,
                              connectionType: contact.bluetoothAddress != null
                                  ? ConnectionType.bluetooth
                                  : ConnectionType.lan,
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
                    child: const Text('Chat',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                )
                    .animate(delay: Duration(milliseconds: i * 40))
                    .fadeIn()
                    .slideX(begin: 0.05);
              },
            ),
    );
  }
}