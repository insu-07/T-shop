import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../features/dashboard/dashboard_page.dart';

class TShopApp extends StatelessWidget {
  const TShopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'T Shop',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const DashboardPage(),
    );
  }
}
