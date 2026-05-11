// lib/screens/bluetooth_screen.dart
//
// Bluetooth Classic device browser — Android only.
// On non-Android platforms the screen shows an "unsupported" message.

import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../providers/chat_provider.dart';
import '../services/bluetooth_service.dart';
import '../theme/app_theme.dart';
import 'chat_screen.dart';
import 'package:permission_handler/permission_handler.dart';

class BluetoothScreen extends StatefulWidget {
  const BluetoothScreen({super.key});

  @override
  State<BluetoothScreen> createState() => _BluetoothScreenState();
}

class _BluetoothScreenState extends State<BluetoothScreen> {
  // `dynamic` avoids importing the Android-only BluetoothDevice type directly.
  List<dynamic> _devices = [];
  bool _loading = true;
  String? _connecting;

  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  @override
  void initState() {
    super.initState();
    if (_isAndroid) _load();
    else setState(() => _loading = false);
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.location,
    ].request();

    final btEnabled = await BtService.instance.isBluetoothEnabled();

    if (!btEnabled) {
      await BtService.instance.enableBluetooth();
    }

      _devices = await BtService.instance.getPairedDevices();

      setState(() => _loading = false);
  }

  Future<void> _connect(dynamic device) async {
    final address = device.address as String;
    final name = (device.name as String?) ?? address;

    setState(() => _connecting = address);

    final provider = context.read<ChatProvider>();
    await provider.connectBluetooth(address, name);

    final convId = 'conv_bt_${address.replaceAll(':', '')}';

    if (mounted) {
      setState(() => _connecting = null);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            conversationId: convId,
            contactId: 'bt_${address.replaceAll(':', '')}',
            contactName: name,
            connectionType: ConnectionType.bluetooth,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        title: const Text(
          'Bluetooth Devices',
          style: TextStyle(
              color: AppTheme.textPrimary, fontWeight: FontWeight.w800),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: AppTheme.textPrimary, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_isAndroid)
            IconButton(
              icon: const Icon(Icons.refresh_rounded, color: AppTheme.accent),
              onPressed: _load,
            ),
        ],
      ),
      body: !_isAndroid
          ? _buildUnsupported()
          : _loading
              ? const Center(
                  child: CircularProgressIndicator(color: AppTheme.accent))
              : _devices.isEmpty
                  ? _buildEmpty()
                  : _buildList(),
    );
  }

  Widget _buildUnsupported() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.bluetooth_disabled_rounded,
              size: 52, color: AppTheme.textMuted),
          const SizedBox(height: 16),
          const Text(
            'Bluetooth Classic is only\nsupported on Android',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 15),
          ),
          const SizedBox(height: 8),
          const Text(
            'Use LAN discovery on other platforms.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.textMuted, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.bluetooth_disabled_rounded,
              size: 48, color: AppTheme.textMuted),
          const SizedBox(height: 16),
          const Text('No paired devices found',
              style: TextStyle(color: AppTheme.textSecondary)),
          const SizedBox(height: 8),
          const Text(
            'Pair devices in your phone\'s\nBluetooth settings first',
            textAlign: TextAlign.center,
            style:
                TextStyle(color: AppTheme.textMuted, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _devices.length,
      separatorBuilder: (_, __) => const Divider(
          height: 0, color: AppTheme.border, indent: 72),
      itemBuilder: (ctx, i) {
        final device = _devices[i];
        final address = device.address as String;
        final name = (device.name as String?) ?? 'Unknown Device';
        final isConnecting = _connecting == address;

        return ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(
              color: AppTheme.accentGlow,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.bluetooth_rounded,
                color: AppTheme.accent, size: 26),
          ),
          title: Text(
            name,
            style: const TextStyle(
                color: AppTheme.textPrimary,
                fontWeight: FontWeight.w600),
          ),
          subtitle: Text(address,
              style: const TextStyle(
                  color: AppTheme.textSecondary, fontSize: 12)),
          trailing: isConnecting
              ? const SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: AppTheme.accent),
                )
              : FilledButton(
                  onPressed: () => _connect(device),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.accent,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 0),
                    minimumSize: const Size(0, 34),
                  ),
                  child: const Text('Connect',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                ),
        )
            .animate(delay: Duration(milliseconds: i * 50))
            .fadeIn()
            .slideX(begin: 0.05);
      },
    );
  }
}
