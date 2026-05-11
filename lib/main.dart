// lib/main.dart
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'providers/chat_provider.dart';
import 'screens/conversations_screen.dart';
import 'services/background_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppTheme.bg,
    ));
    await initBackgroundService();
  }

  runApp(ChangeNotifierProvider(
    create: (_) => ChatProvider()..init(),
    child: const LocalChatApp(),
  ));
}

class LocalChatApp extends StatelessWidget {
  const LocalChatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'LocalChat',
      theme: AppTheme.theme,
      home: const _SplashGate(),
    );
  }
}

class _SplashGate extends StatelessWidget {
  const _SplashGate();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChatProvider>();
    if (!provider.isInitialized) return const _SplashScreen();
    return const ConversationsScreen();
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      body: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 88, height: 88,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [AppTheme.accent, AppTheme.accentDim],
                  begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(26),
              boxShadow: [BoxShadow(color: AppTheme.accent.withOpacity(0.4),
                  blurRadius: 30, spreadRadius: 4)],
            ),
            child: const Icon(Icons.wifi_tethering_rounded, size: 44, color: Colors.black),
          ).animate().scale(curve: Curves.easeOutBack, duration: 600.ms).fadeIn(),
          const SizedBox(height: 24),
          const Text('LocalChat', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900,
              color: AppTheme.textPrimary, letterSpacing: -1))
              .animate(delay: 200.ms).fadeIn().slideY(begin: 0.2),
          const SizedBox(height: 8),
          const Text('Private. Local. Instant.', style: TextStyle(fontSize: 14,
              color: AppTheme.textSecondary, letterSpacing: 0.5))
              .animate(delay: 350.ms).fadeIn(),
          const SizedBox(height: 40),
          const SizedBox(width: 24, height: 24,
              child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.accent))
              .animate(delay: 500.ms).fadeIn(),
        ]),
      ),
    );
  }
}