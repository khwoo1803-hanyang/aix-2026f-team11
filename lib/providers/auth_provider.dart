import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/auth_service.dart';
import '../services/supabase_client.dart';
import 'offline_provider.dart';

final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(supabase, ref.watch(offlineCacheProvider));
});

final sessionProvider = StreamProvider<Session?>((ref) {
  return ref.watch(authServiceProvider).sessionChanges();
});
