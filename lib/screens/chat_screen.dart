// lib/screens/chat_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:collection/collection.dart';

import '../models/models.dart';
import '../providers/chat_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/widgets.dart';

class ChatScreen extends StatefulWidget {
  final String conversationId;
  final String contactId;
  final String contactName;
  final ConnectionType connectionType;

  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.contactId,
    required this.contactName,
    required this.connectionType,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> with WidgetsBindingObserver {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final FocusNode _focus = FocusNode();

  List<Message> _messages = [];
  Contact? _contact;
  bool _isLoading = true;
  bool _showScrollDown = false;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();

    _scroll.addListener(() {
      final atBottom = _scroll.offset >=
          _scroll.position.maxScrollExtent - 100;
      if (_showScrollDown == atBottom) {
        setState(() => _showScrollDown = !atBottom);
      }
    });
  }

  Future<void> _init() async {
    final provider = context.read<ChatProvider>();
    provider.activeConversationId = widget.conversationId;

    _contact = await provider.getContact(widget.contactId);
    _messages = await provider.getMessages(widget.conversationId);

    // Mark all as read
    await provider.markConversationRead(
        widget.conversationId, widget.contactId);

    setState(() => _isLoading = false);
    _scrollToBottom(animated: false);

    // Poll for new messages every 500ms
    _refreshTimer = Timer.periodic(const Duration(milliseconds: 500), (_) async {
      final fresh = await provider.getMessages(widget.conversationId);
      if (mounted && fresh.length != _messages.length) {
        setState(() => _messages = fresh);
        _scrollToBottom();
      } else if (mounted) {
        // Check for status updates
        bool changed = false;
        for (int i = 0; i < fresh.length; i++) {
          if (i < _messages.length &&
              fresh[i].status != _messages[i].status) {
            changed = true;
            break;
          }
        }
        if (changed) setState(() => _messages = fresh);
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    context.read<ChatProvider>().activeConversationId = null;
    WidgetsBinding.instance.removeObserver(this);
    _input.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _init();
    }
  }

  void _scrollToBottom({bool animated = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        if (animated) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        } else {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      }
    });
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty) return;

    _input.clear();
    HapticFeedback.lightImpact();

    final provider = context.read<ChatProvider>();
    final msg = await provider.sendMessage(
      widget.conversationId,
      widget.contactId,
      text,
      widget.connectionType,
    );

    if (msg != null && mounted) {
      setState(() => _messages.add(msg));
      _scrollToBottom();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: AppTheme.accent))
                    : _buildMessageList(),
                if (_showScrollDown)
                  Positioned(
                    right: 16,
                    bottom: 8,
                    child: _ScrollDownButton(onTap: _scrollToBottom),
                  ),
              ],
            ),
          ),
          _buildInputBar(),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: AppTheme.surface,
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_ios_new_rounded,
            color: AppTheme.textPrimary, size: 20),
        onPressed: () => Navigator.pop(context),
      ),
      title: Row(
        children: [
          if (_contact != null)
            ContactAvatar(contact: _contact!, radius: 20)
          else
            const CircleAvatar(
              radius: 20,
              backgroundColor: AppTheme.surfaceHigh,
              child: Icon(Icons.person_rounded, color: AppTheme.textSecondary, size: 20),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.contactName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Text(
                  _contact != null ? formatLastSeen(_contact!) : 'offline',
                  style: TextStyle(
                    fontSize: 11,
                    color: _contact?.isOnline == true
                        ? AppTheme.online
                        : AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        Icon(
          widget.connectionType == ConnectionType.bluetooth
              ? Icons.bluetooth_rounded
              : Icons.wifi_rounded,
          color: AppTheme.accent,
          size: 20,
        ),
        const SizedBox(width: 16),
      ],
    );
  }

  Widget _buildMessageList() {
    if (_messages.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lock_outline_rounded,
                size: 32, color: AppTheme.textMuted),
            const SizedBox(height: 12),
            const Text(
              'Messages are private\non your local network',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
            ),
          ],
        ),
      );
    }

    // Group messages by date
    final grouped = groupBy<Message, String>(
      _messages,
      (m) =>
          '${m.timestamp.year}-${m.timestamp.month}-${m.timestamp.day}',
    );

    final widgets = <Widget>[];
    for (final entry in grouped.entries) {
      final date = entry.value.first.timestamp;
      widgets.add(DateDivider(date: date));
      for (int i = 0; i < entry.value.length; i++) {
        final msg = entry.value[i];
        final prev = i > 0 ? entry.value[i - 1] : null;
        final next = i < entry.value.length - 1 ? entry.value[i + 1] : null;
        final isFirst = prev == null || prev.isMe != msg.isMe;
        final isLast = next == null || next.isMe != msg.isMe;
        widgets.add(_MessageBubble(
          message: msg,
          isFirst: isFirst,
          isLast: isLast,
        ));
      }
    }

    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
      itemCount: widgets.length,
      itemBuilder: (_, i) => widgets[i],
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(
          12, 8, 12, MediaQuery.of(context).viewInsets.bottom + 8),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        border: const Border(top: BorderSide(color: AppTheme.border)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 44, maxHeight: 120),
              decoration: BoxDecoration(
                color: AppTheme.surfaceElevated,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppTheme.border),
              ),
              child: TextField(
                controller: _input,
                focusNode: _focus,
                maxLines: null,
                keyboardType: TextInputType.multiline,
                style: const TextStyle(
                    color: AppTheme.textPrimary, fontSize: 15),
                decoration: const InputDecoration(
                  hintText: 'Message',
                  hintStyle:
                      TextStyle(color: AppTheme.textMuted, fontSize: 15),
                  border: InputBorder.none,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                onSubmitted: (_) => _send(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder(
            valueListenable: _input,
            builder: (_, value, __) {
              final hasText = value.text.trim().isNotEmpty;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: hasText ? AppTheme.accent : AppTheme.surfaceHigh,
                  shape: BoxShape.circle,
                ),
                child: InkWell(
                  onTap: hasText ? _send : null,
                  borderRadius: BorderRadius.circular(22),
                  child: Icon(
                    Icons.send_rounded,
                    size: 20,
                    color: hasText ? Colors.black : AppTheme.textMuted,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// ─── MESSAGE BUBBLE ───────────────────────────────────────────────────────────

class _MessageBubble extends StatelessWidget {
  final Message message;
  final bool isFirst;
  final bool isLast;

  const _MessageBubble({
    required this.message,
    required this.isFirst,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    final isMe = message.isMe;

    final radius = BorderRadius.only(
      topLeft: Radius.circular(isMe || !isFirst ? 18 : 4),
      topRight: Radius.circular(!isMe || !isFirst ? 18 : 4),
      bottomLeft: Radius.circular(isMe || !isLast ? 18 : 4),
      bottomRight: Radius.circular(!isMe || !isLast ? 18 : 4),
    );

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(
          left: isMe ? 64 : 8,
          right: isMe ? 8 : 64,
          top: isFirst ? 6 : 2,
          bottom: isLast ? 6 : 2,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isMe ? AppTheme.msgOut : AppTheme.msgIn,
          borderRadius: radius,
          border: Border.all(
            color: isMe ? AppTheme.accent.withOpacity(0.15) : AppTheme.border,
            width: 0.5,
          ),
          boxShadow: isMe
              ? [
                  BoxShadow(
                    color: AppTheme.accent.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  )
                ]
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message.text,
              style: const TextStyle(
                fontSize: 15,
                color: AppTheme.textPrimary,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 3),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TimeLabel(time: message.timestamp),
                if (isMe) ...[
                  const SizedBox(width: 4),
                  StatusTick(status: message.status, size: 14),
                ],
              ],
            ),
          ],
        ),
      ),
    )
        .animate()
        .fadeIn(duration: 200.ms)
        .scale(
          begin: const Offset(0.92, 0.92),
          duration: 200.ms,
          curve: Curves.easeOutBack,
        );
  }
}

// ─── SCROLL DOWN BUTTON ───────────────────────────────────────────────────────

class _ScrollDownButton extends StatelessWidget {
  final VoidCallback onTap;
  const _ScrollDownButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppTheme.surfaceElevated,
          shape: BoxShape.circle,
          border: Border.all(color: AppTheme.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 8,
            )
          ],
        ),
        child: const Icon(Icons.keyboard_arrow_down_rounded,
            color: AppTheme.accent, size: 22),
      ),
    ).animate().scale(curve: Curves.easeOutBack);
  }
}