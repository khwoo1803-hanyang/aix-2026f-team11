class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.roomId,
    required this.userId,
    required this.content,
    required this.createdAt,
    this.isAssistant = false,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    return ChatMessage(
      id: json['id'] as int,
      roomId: json['room_id'] as String,
      userId: json['user_id'] as String?,
      content: json['content'] as String,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      isAssistant: json['sender'] == 'assistant',
    );
  }

  final int id;
  final String roomId;

  /// 보낸 멤버. AI 도우미 메시지는 null이다.
  final String? userId;
  final String content;
  final DateTime createdAt;

  /// 혼자 쓰는 여행방에서 AI 여행 도우미가 보낸 메시지인지.
  final bool isAssistant;
}

/// 채팅에서 AI 여행 도우미를 부르는 이름.
const aiAssistantName = 'AI 여행 도우미';
