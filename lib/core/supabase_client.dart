import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Provider that exposes the Supabase client instance.
/// This allows us to easily mock or swap it out in testing if needed,
/// adhering to clean architecture.
final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});
