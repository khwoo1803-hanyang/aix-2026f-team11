import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/chat_message.dart';
import 'offline_cache.dart';

const maxMessageLength = 1000;

/// 사용자에게 그대로 보여줄 수 있는 AI 도우미 오류.
class AssistantException implements Exception {
  const AssistantException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ChatService {
  const ChatService(this._client, this._cache);

  final SupabaseClient _client;
  final OfflineCache _cache;

  /// 여행방 메시지를 오래된 순으로 받고, 새 메시지가 오면 목록을 다시 보낸다.
  Stream<List<ChatMessage>> watchMessages(String roomId) {
    return _cache
        .watchRows(
          'messages:$roomId',
          () => _client
              .from('messages')
              .stream(primaryKey: ['id'])
              .eq('room_id', roomId)
              .order('created_at', ascending: true),
        )
        .map((rows) => rows.map(ChatMessage.fromJson).toList());
  }

  Future<void> send({required String roomId, required String content}) {
    return _client.from('messages').insert({
      'room_id': roomId,
      'content': content,
    });
  }

  /// 혼자 쓰는 여행방에서 AI 여행 도우미에게 답장을 부탁한다.
  /// 답장은 서버가 메시지로 저장하므로 [watchMessages]로 들어온다.
  Future<void> askAssistant(String roomId) async {
    try {
      await _client.functions
          .invoke('chat-assistant', body: {'room_id': roomId})
          .timeout(aiTimeout);
    } on FunctionException catch (error) {
      throw describeAssistantError(error.details);
    } on TimeoutException {
      throw const AssistantException('AI 답장이 늦어지고 있어요. 답장이 오면 채팅에 자동으로 나타나요.');
    } catch (error) {
      if (isNetworkError(error)) {
        throw const AssistantException(networkErrorMessage);
      }
      rethrow;
    }
  }
}

AssistantException describeAssistantError(Object? details) {
  final code = details is Map ? details['error'] : null;
  final reason = details is Map ? details['reason'] : null;
  return AssistantException(switch (code) {
    'cooldown' => '조금 천천히 보내 주세요. 몇 초 뒤에 AI가 답할 수 있어요.',
    'daily_limit' => '오늘은 이 여행방에서 AI와 더 대화할 수 없어요. 내일 다시 이어가 주세요.',
    'not_solo_room' => 'AI 여행 도우미는 혼자 가는 여행방에서만 쓸 수 있어요.',
    'not_room_member' => '이 여행방의 멤버만 AI와 대화할 수 있어요.',
    'not_signed_in' => '다시 로그인해 주세요.',
    'ai_failed' when reason == 'ai_key_missing' || reason == 'ai_no_credit' =>
      'AI 여행 도우미가 아직 준비되지 않았어요. 관리자에게 알려 주세요.',
    'ai_failed' => 'AI가 응답하지 않았어요. 메시지를 하나 더 보내면 다시 답해요.',
    _ => 'AI 답장을 받지 못했어요. 잠시 뒤 다시 시도해 주세요.',
  });
}
