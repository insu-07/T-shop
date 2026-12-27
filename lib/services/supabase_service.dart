import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  SupabaseService._();

  static bool isConfigured = false;

  static SupabaseClient get client => Supabase.instance.client;

  static Future<bool> hasActiveAdminProfile(String userId) async {
    final profile = await client
        .from('profiles')
        .select('role, is_active')
        .eq('id', userId)
        .maybeSingle();

    return profile != null &&
        profile['role'] == 'admin' &&
        profile['is_active'] == true;
  }

  static Future<String?> signInAdmin({
    required String email,
    required String password,
  }) async {
    final response = await client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );

    final user = response.user;
    if (user == null) return 'Sign-in failed. Please try again.';

    final allowed = await hasActiveAdminProfile(user.id);
    if (!allowed) {
      await client.auth.signOut();
      return 'This account does not have active administrator access.';
    }

    return null;
  }

  static Future<void> signOut() => client.auth.signOut();
}
