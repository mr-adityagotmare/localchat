// lib/widgets/widgets.dart
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import 'package:intl/intl.dart';

class ContactAvatar extends StatelessWidget {
  final Contact contact;
  final double radius;
  const ContactAvatar({super.key, required this.contact, this.radius = 24});

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      CircleAvatar(
        radius: radius,
        backgroundColor: contact.color.withOpacity(0.18),
        child: Text(contact.initials,
            style: TextStyle(fontSize: radius * 0.65, fontWeight: FontWeight.w700,
                color: contact.color, letterSpacing: -0.5)),
      ),
      Positioned(right: 0, bottom: 0,
          child: OnlineDot(isOnline: contact.isOnline, size: radius * 0.42)),
    ]);
  }
}

class OnlineDot extends StatefulWidget {
  final bool isOnline;
  final double size;
  const OnlineDot({super.key, required this.isOnline, this.size = 10});
  @override State<OnlineDot> createState() => _OnlineDotState();
}

class _OnlineDotState extends State<OnlineDot> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _pulse;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(seconds: 2))..repeat(reverse: true);
    _pulse = Tween<double>(begin: 0.8, end: 1.2).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override void dispose() { _ctrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (!widget.isOnline) {
      return Container(width: widget.size, height: widget.size,
          decoration: BoxDecoration(color: AppTheme.offline, shape: BoxShape.circle,
              border: Border.all(color: AppTheme.surface, width: 1.5)));
    }
    return AnimatedBuilder(
      animation: _pulse,
      builder: (_, __) => Transform.scale(scale: _pulse.value,
          child: Container(width: widget.size, height: widget.size,
              decoration: BoxDecoration(color: AppTheme.online, shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.surface, width: 1.5),
                  boxShadow: [BoxShadow(color: AppTheme.online.withOpacity(0.5),
                      blurRadius: widget.size, spreadRadius: 1)]))),
    );
  }
}

class StatusTick extends StatelessWidget {
  final MessageStatus status;
  final double size;
  const StatusTick({super.key, required this.status, this.size = 16});

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case MessageStatus.sending:
        return Icon(Icons.access_time_rounded, size: size, color: AppTheme.textMuted);
      case MessageStatus.sent:
        return Icon(Icons.check_rounded, size: size, color: AppTheme.sentColor);
      case MessageStatus.delivered:
        return _doubleTick(AppTheme.deliveredColor);
      case MessageStatus.read:
        return _doubleTick(AppTheme.readColor);
    }
  }

  Widget _doubleTick(Color color) => SizedBox(width: size * 1.4, height: size,
      child: Stack(children: [
        Positioned(left: 0, child: Icon(Icons.check_rounded, size: size, color: color)),
        Positioned(left: size * 0.5, child: Icon(Icons.check_rounded, size: size, color: color)),
      ]));
}

class TimeLabel extends StatelessWidget {
  final DateTime time;
  final bool showDate;
  const TimeLabel({super.key, required this.time, this.showDate = false});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    String label;
    if (showDate) {
      if (_isSameDay(time, now)) label = DateFormat('HH:mm').format(time);
      else if (_isYesterday(time, now)) label = 'Yesterday';
      else label = DateFormat('dd/MM/yy').format(time);
    } else {
      label = DateFormat('HH:mm').format(time);
    }
    return Text(label, style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary));
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
  bool _isYesterday(DateTime a, DateTime b) => _isSameDay(a, b.subtract(const Duration(days: 1)));
}

String formatLastSeen(Contact contact) {
  if (contact.isOnline) return 'online';
  final seen = contact.lastSeen;
  if (seen == null) return 'offline';
  final diff = DateTime.now().difference(seen);
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inMinutes < 60) return 'last seen ${diff.inMinutes}m ago';
  if (diff.inHours < 24) return 'last seen ${diff.inHours}h ago';
  return 'last seen ${DateFormat('dd MMM').format(seen)}';
}

class DateDivider extends StatelessWidget {
  final DateTime date;
  const DateDivider({super.key, required this.date});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    String label;
    if (_isSameDay(date, now)) label = 'TODAY';
    else if (_isYesterday(date, now)) label = 'YESTERDAY';
    else label = DateFormat('dd MMMM yyyy').format(date).toUpperCase();

    return Center(child: Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(color: AppTheme.surfaceElevated,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.border)),
      child: Text(label, style: const TextStyle(fontSize: 10, letterSpacing: 1.2,
          color: AppTheme.textSecondary, fontWeight: FontWeight.w600)),
    ));
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
  bool _isYesterday(DateTime a, DateTime b) => _isSameDay(a, b.subtract(const Duration(days: 1)));
}