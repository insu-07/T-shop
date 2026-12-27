import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/supabase_service.dart';
import '../auth/login_page.dart';
import '../dashboard/dashboard_page.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _authSubscription;
  bool _checking = true;
  bool _authorized = false;

  @override
  void initState() {
    super.initState();
    if (!SupabaseService.isConfigured) {
      _checking = false;
      return;
    }

    _authSubscription = SupabaseService.client.auth.onAuthStateChange.listen(
      (state) => _validateSession(state.session),
    );
    _validateSession(SupabaseService.client.auth.currentSession);
  }

  Future<void> _validateSession(Session? session) async {
    if (!mounted) return;
    if (session == null) {
      setState(() {
        _authorized = false;
        _checking = false;
      });
      return;
    }

    setState(() => _checking = true);
    try {
      final allowed = await SupabaseService.hasActiveAdminProfile(session.user.id);
      if (!mounted) return;
      setState(() {
        _authorized = allowed;
        _checking = false;
      });
      if (!allowed) {
        await SupabaseService.signOut();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _authorized = false;
        _checking = false;
      });
      await SupabaseService.signOut();
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_authorized) return const DashboardPage();
    return const LoginPage();
  }
}
