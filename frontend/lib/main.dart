import 'package:flutter/material.dart';
import 'services/api_service.dart';
import 'screens/chat_screen.dart';
import 'screens/login_screen.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const JarvisApp());
}

class JarvisApp extends StatelessWidget {
  const JarvisApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'JARVIS AI',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark, // default per Section 11 dark, futuristic theme
      home: const _AuthGate(),
    );
  }
}

/// Decides whether to show Login or Chat based on stored auth token.
class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: ApiService().isLoggedIn(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Container(
            decoration: BoxDecoration(gradient: AppTheme.backgroundGradient),
            child: const Center(child: CircularProgressIndicator(color: Colors.white)),
          );
        }
        return snapshot.data! ? const ChatScreen() : const LoginScreen();
      },
    );
  }
}
