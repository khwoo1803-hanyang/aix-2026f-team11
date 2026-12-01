import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:travel_planner/app/offline_banner.dart';
import 'package:travel_planner/providers/offline_provider.dart';
import 'package:travel_planner/services/offline_cache.dart';

const _rows = [
  {'id': 'a', 'name': '성산일출봉'},
];

void main() {
  test('네트워크·실시간 연결 오류만 네트워크 오류로 본다', () {
    expect(isNetworkError(ClientException('Failed host lookup')), isTrue);
    expect(
      isNetworkError(
        const RealtimeSubscribeException(RealtimeSubscribeStatus.channelError),
      ),
      isTrue,
    );
    expect(isNetworkError(TimeoutException('slow')), isTrue);
    expect(
      isNetworkError(const PostgrestException(message: 'denied')),
      isFalse,
    );
  });

  test('받은 행을 저장하고, 다음에 열면 저장한 행을 먼저 보낸다', () async {
    final store = MemoryCacheStore();
    final live = StreamController<JsonRows>();

    final first = OfflineCache(store).watchRows('places:r', () => live.stream);
    final received = <JsonRows>[];
    final sub = first.listen(received.add);
    await pumpEventQueue();
    live.add(_rows);
    await pumpEventQueue();
    expect(received, [_rows]);
    await sub.cancel();

    // 다시 켰는데 서버에 닿지 못하는 경우
    final cache = OfflineCache(store);
    final offline = cache.watchRows(
      'places:r',
      () => Stream.error(ClientException('offline')),
    );
    final events = <Object>[];
    offline.listen(events.add, onError: events.add);
    await pumpEventQueue();
    expect(events, [_rows]);
    expect(cache.isOffline.value, isTrue);
  });

  test('저장한 행이 없으면 네트워크 오류를 그대로 넘긴다', () async {
    final cache = OfflineCache(MemoryCacheStore());
    final stream = cache.watchRows(
      'places:r',
      () => Stream.error(ClientException('offline')),
    );
    await expectLater(stream, emitsError(isA<ClientException>()));
    expect(cache.isOffline.value, isTrue);
  });

  test('네트워크 오류가 아니면 캐시가 있어도 오류를 넘긴다', () async {
    final store = MemoryCacheStore()..values['places:r'] = '[]';
    final stream = OfflineCache(store).watchRows(
      'places:r',
      () => Stream.error(const PostgrestException(message: 'denied')),
    );
    await expectLater(
      stream,
      emitsInOrder([isEmpty, emitsError(isA<PostgrestException>())]),
    );
  });

  test('연결이 돌아와 새 데이터가 오면 오프라인 표시를 끈다', () async {
    final cache = OfflineCache(MemoryCacheStore());
    final live = StreamController<JsonRows>();
    cache.watchRows('k', () => live.stream).listen((_) {}, onError: (_) {});
    await pumpEventQueue();
    live.addError(ClientException('offline'));
    await pumpEventQueue();
    expect(cache.isOffline.value, isTrue);
    live.add(_rows);
    await pumpEventQueue();
    expect(cache.isOffline.value, isFalse);
  });

  test('목록 조회가 네트워크 오류면 저장한 목록을 돌려준다', () async {
    final cache = OfflineCache(MemoryCacheStore());
    expect(await cache.fetchRows('my_rooms', () async => _rows), _rows);
    final rows = await cache.fetchRows(
      'my_rooms',
      () => Future.error(ClientException('offline')),
    );
    expect(rows, _rows);
    expect(cache.isOffline.value, isTrue);
  });

  test('로그아웃하면 저장한 데이터를 지운다', () async {
    final store = MemoryCacheStore();
    final cache = OfflineCache(store);
    await cache.fetchRows('my_rooms', () async => _rows);
    await pumpEventQueue();
    await cache.clear();
    await expectLater(
      cache.fetchRows('my_rooms', () => Future.error(ClientException('x'))),
      throwsA(isA<ClientException>()),
    );
  });

  testWidgets('오프라인이면 안내 띠가 보인다', (tester) async {
    final cache = OfflineCache(MemoryCacheStore());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [offlineCacheProvider.overrideWithValue(cache)],
        child: const MaterialApp(
          home: OfflineBanner(child: Scaffold(body: Text('일정'))),
        ),
      ),
    );
    expect(find.textContaining('오프라인'), findsNothing);

    cache.isOffline.value = true;
    await tester.pump();
    expect(find.textContaining('오프라인'), findsOneWidget);
    expect(find.text('일정'), findsOneWidget);
  });
}
