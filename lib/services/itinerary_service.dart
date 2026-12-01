import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/itinerary.dart';
import 'offline_cache.dart';

/// 사용자에게 그대로 보여줄 수 있는 장소·일정 오류.
class ItineraryException implements Exception {
  const ItineraryException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ItineraryService {
  const ItineraryService(this._client, this._cache);

  final SupabaseClient _client;
  final OfflineCache _cache;

  Stream<List<Place>> watchPlaces(String roomId) {
    return _cache
        .watchRows(
          'places:$roomId',
          () => _client
              .from('places')
              .stream(primaryKey: ['id'])
              .eq('room_id', roomId),
        )
        .map((rows) => rows.map(Place.fromJson).toList());
  }

  Stream<List<PlaceVote>> watchPlaceVotes(String roomId) {
    return _cache
        .watchRows(
          'place_votes:$roomId',
          () => _client
              .from('place_votes')
              .stream(primaryKey: ['place_id', 'user_id'])
              .eq('room_id', roomId),
        )
        .map((rows) => rows.map(PlaceVote.fromJson).toList());
  }

  Stream<List<ItineraryDay>> watchDays(String roomId) {
    return _cache
        .watchRows(
          'itinerary_days:$roomId',
          () => _client
              .from('itinerary_days')
              .stream(primaryKey: ['id'])
              .eq('room_id', roomId)
              .order('day_number', ascending: true),
        )
        .map((rows) => rows.map(ItineraryDay.fromJson).toList());
  }

  Stream<List<ItineraryItem>> watchItems(String roomId) {
    return _cache
        .watchRows(
          'itinerary_items:$roomId',
          () => _client
              .from('itinerary_items')
              .stream(primaryKey: ['id'])
              .eq('room_id', roomId),
        )
        .map((rows) => rows.map(ItineraryItem.fromJson).toList());
  }

  Future<void> addPlace({
    required String roomId,
    required String name,
    required PlaceCategory category,
    String? address,
    String? memo,
    String? googlePlaceId,
    double? lat,
    double? lng,
  }) {
    return _run(
      () => _client.from('places').insert({
        'room_id': roomId,
        'name': name,
        'category': category.value,
        if (address != null && address.isNotEmpty) 'address': address,
        if (memo != null && memo.isNotEmpty) 'memo': memo,
        'google_place_id': ?googlePlaceId,
        if (lat != null && lng != null) ...{'lat': lat, 'lng': lng},
      }),
    );
  }

  /// Google 장소 검색 (Edge Function `search-places`). 확정된 여행지 근처를 먼저 찾는다.
  Future<List<PlaceSearchResult>> searchPlaces({
    required String roomId,
    required String query,
  }) => _findPlaces(roomId: roomId, query: query, recommend: false);

  Future<List<PlaceSearchResult>> recommendPlaces({
    required String roomId,
    required String preference,
  }) => _findPlaces(roomId: roomId, query: preference, recommend: true);

  Future<List<PlaceSearchResult>> _findPlaces({
    required String roomId,
    required String query,
    required bool recommend,
  }) async {
    try {
      final response = await _client.functions
          .invoke(
            'search-places',
            body: {
              'room_id': roomId,
              if (!recommend) 'query': query,
              if (recommend) 'preference': query,
              if (recommend) 'mode': 'recommend',
            },
          )
          .timeout(recommend ? aiTimeout : const Duration(seconds: 20));
      final data = response.data as Map<String, dynamic>;
      return (data['results'] as List? ?? const [])
          .cast<Map<String, dynamic>>()
          .map(PlaceSearchResult.fromJson)
          .toList();
    } on FunctionException catch (error) {
      throw describePlaceSearchError(error.details);
    } on TimeoutException {
      throw const ItineraryException('검색이 오래 걸리고 있어요. 다시 시도해 주세요.');
    } catch (error) {
      if (isNetworkError(error)) {
        throw const ItineraryException(networkErrorMessage);
      }
      rethrow;
    }
  }

  /// 장소를 지우면 그 장소가 들어간 일정도 함께 지워진다.
  Future<void> deletePlace(String placeId) {
    return _run(() => _client.from('places').delete().eq('id', placeId));
  }

  Future<void> setLike({required String placeId, required bool liked}) {
    final userId = _client.auth.currentUser?.id;
    return _run(() async {
      if (liked) {
        await _client
            .from('place_votes')
            .upsert(
              {'place_id': placeId},
              onConflict: 'place_id,user_id',
              ignoreDuplicates: true,
            );
      } else {
        await _client
            .from('place_votes')
            .delete()
            .eq('place_id', placeId)
            .eq('user_id', userId ?? '');
      }
    });
  }

  Future<void> addDay({required String roomId, required int dayNumber}) {
    return _run(
      () => _client.from('itinerary_days').insert({
        'room_id': roomId,
        'day_number': dayNumber,
      }),
    );
  }

  /// 일차를 지우면 그날 일정도 함께 지워진다.
  Future<void> deleteDay(String dayId) {
    return _run(() => _client.from('itinerary_days').delete().eq('id', dayId));
  }

  /// 일차의 맨 뒤에 장소를 넣는다.
  Future<void> addItem({
    required String dayId,
    required String placeId,
    TimeOfDay? visitTime,
  }) {
    return _run(
      () => _client.from('itinerary_items').insert({
        'day_id': dayId,
        'place_id': placeId,
        if (visitTime != null) 'visit_time': formatVisitTime(visitTime),
      }),
    );
  }

  Future<void> updateItem({
    required String itemId,
    required TimeOfDay? visitTime,
    required String? memo,
  }) {
    return _run(
      () => _client
          .from('itinerary_items')
          .update({
            'visit_time': visitTime == null ? null : formatVisitTime(visitTime),
            'memo': memo == null || memo.isEmpty ? null : memo,
          })
          .eq('id', itemId),
    );
  }

  Future<void> deleteItem(String itemId) {
    return _run(
      () => _client.from('itinerary_items').delete().eq('id', itemId),
    );
  }

  /// 일차 안의 순서를 [orderedIds] 순서로 바꾼다.
  Future<void> reorder({
    required String dayId,
    required List<String> orderedIds,
  }) {
    return _run(
      () => _client.rpc(
        'reorder_itinerary',
        params: {'target_day': dayId, 'ordered_ids': orderedIds},
      ),
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on PostgrestException catch (error) {
      throw describeItineraryError(error.code, error.message);
    }
  }
}

ItineraryException describeItineraryError(String? code, String message) {
  if (message.contains('order_out_of_date')) {
    return const ItineraryException('다른 멤버가 일정을 바꿨어요. 바뀐 일정을 보고 다시 옮겨 주세요.');
  }
  if (message.contains('place_not_in_room')) {
    return const ItineraryException('이 여행방의 장소만 일정에 넣을 수 있어요.');
  }
  if (code == '23505') {
    return const ItineraryException('이미 있는 항목이에요.');
  }
  return const ItineraryException('요청을 처리하지 못했어요. 다시 시도해 주세요.');
}

ItineraryException describePlaceSearchError(Object? details) {
  final code = details is Map ? details['error'] : null;
  return ItineraryException(switch (code) {
    'invalid_body' => '장소 추천 기능에 필요한 서버 업데이트가 적용되지 않았어요.',
    'no_destination' => '여행지를 먼저 확정해 주세요.',
    'recommendation_limit' => '오늘은 이 여행방에서 AI 장소 추천을 더 받을 수 없어요.',
    'cooldown' => '30초 뒤에 장소를 다시 추천받을 수 있어요.',
    'ai_unavailable' => 'AI 장소 추천이 아직 준비되지 않았어요.',
    'ai_failed' => 'AI 장소 추천에 실패했어요. 잠시 후 다시 시도해 주세요.',
    'query_too_short' => '검색어를 두 글자 이상 입력해 주세요.',
    'daily_limit' => '오늘은 이 여행방에서 검색을 더 할 수 없어요. 직접 입력해 주세요.',
    'not_room_member' => '이 여행방의 멤버만 검색할 수 있어요.',
    'not_signed_in' => '다시 로그인해 주세요.',
    'search_unavailable' => '장소 검색이 아직 준비되지 않았어요. 직접 입력해 주세요.',
    _ => '장소를 찾지 못했어요. 잠시 뒤 다시 시도하거나 직접 입력해 주세요.',
  });
}
