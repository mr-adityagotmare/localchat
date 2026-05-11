// lib/screens/ConnectionScreen.dart
// Simple placeholder screen shown while the app establishes a connection.
// The content here was previously a dangling code snippet — now a proper widget.
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'bluetooth_screen.dart';
import 'dart:io';
class ConnectionScreen extends StatelessWidget {
  const ConnectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        title: const Text(
          'Connect',
          style: TextStyle(color: AppTheme.textPrimary),
        ),
        actions: [
        if (Platform.isAndroid)
          IconButton(
            icon: const Icon(Icons.bluetooth, color: AppTheme.accent),
            tooltip: 'Bluetooth',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const BluetoothScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: const Center(
        child: Text(
          'Select a connection method',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
      ),
    );
  }
}
