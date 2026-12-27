import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../features/auth/auth_gate.dart';

class TShopApp extends StatelessWidget {
  const TShopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'T Shop',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const AuthGate(),
    );
  }
}
