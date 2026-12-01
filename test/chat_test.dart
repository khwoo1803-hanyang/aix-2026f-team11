import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:travel_planner/app/screens/chat/chat_sheet.dart';
import 'package:travel_planner/models/chat_message.dart';
import 'package:travel_planner/models/travel_room.dart';
import 'package:travel_planner/providers/chat_provider.dart';
import 'package:travel_planner/providers/room_provider.dart';
import 'package:travel_planner/services/chat_service.dart';

class _FakeChatService implements ChatService {
  _FakeChatService({this.withAssistantReply = false});

  final bool withAssistantReply;
  final sent = <String>[];
  var assistantCalls = 0;

  @override
  Stream<List<ChatMessage>> watchMessages(String roomId) {
    return Stream.value([
      if (withAssistantReply)
        ChatMessage(
          id: 3,
          roomId: roomId,
          userId: null,
          content: '출발은 어디에서 하세요?',
          createdAt: DateTime(2026, 11, 18, 9, 7),
          isAssistant: true,
        ),
      ChatMessage(
        id: 1,
        roomId: roomId,
        userId: 'friend',
        content: '차 1대로 가자',
        createdAt: DateTime(2026, 11, 18, 9, 5),
      ),
      ChatMessage(
        id: 2,
        roomId: roomId,
        userId: 'me',
        content: '좋아',
        createdAt: DateTime(2026, 11, 18, 9, 6),
      ),
    ]);
  }

  @override
  Future<void> send({required String roomId, required String content}) async {
    sent.add(content);
  }

  @override
  Future<void> askAssistant(String roomId) async {
    assistantCalls++;
  }
}

TravelRoom _room({required int expected}) => TravelRoom(
  id: 'room1',
  name: '바다 여행',
  inviteCode: 'ABCDEF',
  ownerId: 'me',
  expectedMembers: expected,
  createdAt: DateTime(2026, 11, 18),
);

Widget _sheet(_FakeChatService chat, {int expected = 2}) {
  return ProviderScope(
    overrides: [
      chatServiceProvider.overrideWithValue(chat),
      roomProvider('room1')
          .overrideWith((ref) => Stream.value(_room(expected: expected))),
      currentUserIdProvider.overrideWithValue('me'),
      roomMembersProvider('room1').overrideWith(
        (ref) async => const [
          RoomMember(userId: 'me', nickname: '현우', isOwner: true),
          RoomMember(userId: 'friend', nickname: '영욱', isOwner: false),
        ],
      ),
    ],
    child: const MaterialApp(
      home: Scaffold(body: ChatSheet(roomId: 'room1')),
    ),
  );
}

void main() {
  test('메시지 JSON을 읽는다', () {
    final message = ChatMessage.fromJson({
      'id': 7,
      'room_id': 'r',
      'user_id': 'u',
      'content': '안녕',
      'created_at': '2026-11-18T00:00:00+00:00',
    });

    expect(message.id, 7);
    expect(message.content, '안녕');
  });

  testWidgets('다른 멤버 메시지에는 닉네임을 표시한다', (tester) async {
    await tester.pumpWidget(_sheet(_FakeChatService()));
    await tester.pumpAndSettle();

    expect(find.text('차 1대로 가자'), findsOneWidget);
    expect(find.text('좋아'), findsOneWidget);
    expect(find.text('영욱'), findsOneWidget);
    expect(find.text('현우'), findsNothing);
  });

  testWidgets('앞뒤 공백을 지우고 보내며, 빈 메시지는 보내지 않는다', (tester) async {
    final chat = _FakeChatService();
    await tester.pumpWidget(_sheet(chat));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('chat-input')), '   ');
    await tester.tap(find.byTooltip('보내기'));
    await tester.pump();
    expect(chat.sent, isEmpty);

    await tester.enterText(find.byKey(const Key('chat-input')), '  3박 어때?  ');
    await tester.tap(find.byTooltip('보내기'));
    await tester.pumpAndSettle();

    expect(chat.sent, ['3박 어때?']);
    expect(find.widgetWithText(TextField, '3박 어때?'), findsNothing);
  });

  test('AI 도우미 메시지 JSON을 읽는다', () {
    final message = ChatMessage.fromJson({
      'id': 8,
      'room_id': 'r',
      'user_id': null,
      'sender': 'assistant',
      'content': '예산은 어느 정도세요?',
      'created_at': '2026-11-18T00:00:00+00:00',
    });

    expect(message.isAssistant, isTrue);
    expect(message.userId, isNull);
  });

  test('sender가 없는 예전 메시지는 사람 메시지로 읽는다', () {
    final message = ChatMessage.fromJson({
      'id': 9,
      'room_id': 'r',
      'user_id': 'u',
      'content': '안녕',
      'created_at': '2026-11-18T00:00:00+00:00',
    });

    expect(message.isAssistant, isFalse);
  });

  testWidgets('친구와 가는 여행방에서는 AI에게 답장을 부탁하지 않는다', (tester) async {
    final chat = _FakeChatService();
    await tester.pumpWidget(_sheet(chat, expected: 3));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('chat-input')), '부산 어때?');
    await tester.tap(find.byTooltip('보내기'));
    await tester.pumpAndSettle();

    expect(chat.sent, ['부산 어때?']);
    expect(chat.assistantCalls, 0);
    expect(find.byKey(const Key('assistant-notice')), findsNothing);
    expect(find.text('여행방 채팅'), findsOneWidget);
  });

  testWidgets('혼자 가는 여행방에서는 보낸 뒤 AI 도우미가 답한다', (tester) async {
    final chat = _FakeChatService(withAssistantReply: true);
    await tester.pumpWidget(_sheet(chat, expected: 1));
    await tester.pumpAndSettle();

    expect(find.text(aiAssistantName), findsNWidgets(2)); // 제목과 말풍선 이름
    expect(find.text('출발은 어디에서 하세요?'), findsOneWidget);
    expect(find.byKey(const Key('assistant-notice')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('chat-input')), '서울에서 가요');
    await tester.tap(find.byTooltip('보내기'));
    await tester.pumpAndSettle();

    expect(chat.sent, ['서울에서 가요']);
    expect(chat.assistantCalls, 1);
  });

  test('AI 도우미 오류를 사용자 문구로 바꾼다', () {
    expect(
      describeAssistantError({'error': 'daily_limit'}).message,
      contains('오늘은'),
    );
    expect(
      describeAssistantError({'error': 'ai_failed', 'reason': 'ai_no_credit'})
          .message,
      contains('준비되지 않았어요'),
    );
    expect(
      describeAssistantError({'error': 'not_solo_room'}).message,
      contains('혼자'),
    );
  });

  testWidgets('Enter로 보낸 뒤에도 입력칸에 커서가 남아 바로 다음 메시지를 칠 수 있다', (tester) async {
    final chat = _FakeChatService();
    await tester.pumpWidget(_sheet(chat));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('chat-input')));
    await tester.enterText(find.byKey(const Key('chat-input')), '강릉 어때?');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();

    expect(chat.sent, ['강릉 어때?']);
    final input = tester.widget<TextField>(find.byKey(const Key('chat-input')));
    expect(input.focusNode?.hasFocus, isTrue);
  });
}
