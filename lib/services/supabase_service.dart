import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  SupabaseService._();

  static bool isConfigured = false;

  static SupabaseClient get client => Supabase.instance.client;

  static Future<String?> getActiveRole(String userId) async {
    final profile = await client
        .from('profiles')
        .select('role, is_active')
        .eq('id', userId)
        .maybeSingle();

    if (profile == null || profile['is_active'] != true) return null;
    final role = profile['role']?.toString();
    if (role != 'admin' && role != 'cook' && role != 'waiter') return null;
    return role;
  }

  static Future<String?> signIn({
    required String email,
    required String password,
  }) async {
    final response = await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );

    final user = response.user;
    if (user == null) return 'Sign-in failed. Please try again.';

    final role = await getActiveRole(user.id);
    if (role == null) {
      await client.auth.signOut();
      return 'This account does not have active Admin, Cook or Waiter access.';
    }

    return null;
  }

  static Future<void> signOut() => client.auth.signOut();
}
