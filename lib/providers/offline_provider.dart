import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/offline_cache.dart';

/// 마지막으로 받은 여행방·일정 데이터를 기기에 남겨 두는 캐시.
final offlineCacheProvider = Provider<OfflineCache>((ref) {
  return OfflineCache(SharedPreferencesCacheStore());
});
