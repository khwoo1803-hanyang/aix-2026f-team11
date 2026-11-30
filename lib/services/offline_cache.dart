import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show ClientException;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef JsonRows = List<Map<String, dynamic>>;

/// 인터넷이 끊겼거나 서버에 닿지 못해 난 오류인지.
bool isNetworkError(Object error) =>
    error is ClientException ||
    error is RealtimeSubscribeException ||
    error is TimeoutException ||
    error is AuthRetryableFetchException;

const networkErrorMessage = '인터넷 연결을 확인한 뒤 다시 시도해 주세요.';

/// AI 기능(Edge Function)을 기다리는 최대 시간. 넘기면 결과는 실시간으로 받는다.
const aiTimeout = Duration(seconds: 90);

/// 캐시를 저장할 곳. 앱에서는 기기 저장소, 테스트에서는 메모리를 쓴다.
abstract interface class CacheStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> clear();
}

class SharedPreferencesCacheStore implements CacheStore {
  /// Supabase 로그인 정보도 같은 저장소에 있으니 이 접두어가 붙은 키만 지운다.
  static const _prefix = 'offline_cache:';

  // 처음 쓸 때 만든다. 저장소를 못 쓰는 환경(테스트 등)이면 캐시 없이 동작한다.
  late final _prefs = SharedPreferencesAsync();

  @override
  Future<String?> read(String key) => _prefs.getString('$_prefix$key');

  @override
  Future<void> write(String key, String value) =>
      _prefs.setString('$_prefix$key', value);

  @override
  Future<void> clear() async {
    final keys = await _prefs.getKeys();
    await _prefs.clear(
      allowList: keys.where((key) => key.startsWith(_prefix)).toSet(),
    );
  }
}

class MemoryCacheStore implements CacheStore {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<void> clear() async => values.clear();
}

/// 마지막으로 받은 서버 데이터를 기기에 남겨 두고, 연결이 끊기면 그 데이터를 보여준다.
class OfflineCache {
  OfflineCache(this._store);

  final CacheStore _store;

  /// 서버에 닿지 못해 저장해 둔 데이터를 보여주는 중인지.
  final isOffline = ValueNotifier(false);

  /// 저장해 둔 행을 먼저 보내고, 그다음 [live]에서 받은 행을 보내며 저장한다.
  /// 보여줄 데이터가 있으면 네트워크 오류는 화면에 넘기지 않고 오프라인으로만 표시한다.
  Stream<JsonRows> watchRows(String key, Stream<JsonRows> Function() live) {
    late final StreamController<JsonRows> controller;
    StreamSubscription<JsonRows>? subscription;
    var cancelled = false;
    var hasData = false;

    Future<void> start() async {
      final cached = await _read(key);
      if (cancelled) return;
      if (cached != null) {
        hasData = true;
        controller.add(cached);
      }
      subscription = live().listen(
        (rows) {
          hasData = true;
          isOffline.value = false;
          controller.add(rows);
          unawaited(_write(key, rows));
        },
        onError: (Object error, StackTrace stackTrace) {
          if (isNetworkError(error)) {
            isOffline.value = true;
            if (hasData) return;
          }
          controller.addError(error, stackTrace);
        },
        onDone: controller.close,
      );
    }

    controller = StreamController<JsonRows>(
      onListen: () => unawaited(start()),
      onCancel: () {
        cancelled = true;
        return subscription?.cancel();
      },
    );
    return controller.stream;
  }

  /// 서버에서 받아 저장한다. 네트워크 오류면 저장해 둔 행을 돌려준다.
  Future<JsonRows> fetchRows(
    String key,
    Future<JsonRows> Function() fetch,
  ) async {
    try {
      final rows = await fetch().timeout(const Duration(seconds: 10));
      isOffline.value = false;
      unawaited(_write(key, rows));
      return rows;
    } catch (error) {
      if (!isNetworkError(error)) rethrow;
      isOffline.value = true;
      final cached = await _read(key);
      if (cached == null) rethrow;
      return cached;
    }
  }

  /// 로그아웃할 때 다른 사람이 이 기기에서 내 여행방을 보지 못하게 지운다.
  Future<void> clear() async {
    isOffline.value = false;
    try {
      await _store.clear();
    } catch (error) {
      debugPrint('offline cache clear failed: $error');
    }
  }

  Future<JsonRows?> _read(String key) async {
    try {
      final raw = await _store.read(key);
      if (raw == null) return null;
      return [
        for (final row in jsonDecode(raw) as List)
          Map<String, dynamic>.from(row as Map),
      ];
    } catch (error) {
      // 저장소를 못 읽거나 내용이 깨졌으면 캐시가 없는 것으로 본다.
      debugPrint('offline cache read failed ($key): $error');
      return null;
    }
  }

  Future<void> _write(String key, JsonRows rows) async {
    try {
      await _store.write(key, jsonEncode(rows));
    } catch (error) {
      debugPrint('offline cache write failed ($key): $error');
    }
  }
}
