import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../models/chat_message.dart';
import '../../../providers/chat_provider.dart';
import '../../../providers/room_provider.dart';
import '../../../services/chat_service.dart';
import '../../../services/offline_cache.dart';

/// 여행방 어느 화면에서든 오른쪽 아래 버튼으로 여는 채팅창.
Future<void> showChatSheet(BuildContext context, String roomId) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => FractionallySizedBox(
      heightFactor: 0.85,
      child: ChatSheet(roomId: roomId),
    ),
  );
}

class ChatButton extends StatelessWidget {
  const ChatButton({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      tooltip: '채팅',
      onPressed: () => showChatSheet(context, roomId),
      child: const Icon(Icons.chat_bubble_outline),
    );
  }
}

class ChatSheet extends ConsumerStatefulWidget {
  const ChatSheet({super.key, required this.roomId});

  final String roomId;

  @override
  ConsumerState<ChatSheet> createState() => _ChatSheetState();
}

class _ChatSheetState extends ConsumerState<ChatSheet> {
  final _input = TextEditingController();
  final _inputFocus = FocusNode();
  final _requestedMembers = <String>{};
  bool _sending = false;
  bool _waitingForAssistant = false;

  @override
  void dispose() {
    _input.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  bool get _isSolo =>
      ref.read(roomProvider(widget.roomId)).value?.isSolo ?? false;

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(chatServiceProvider)
          .send(roomId: widget.roomId, content: text);
      _input.clear();
      // Enter로 보내면 입력칸에서 커서가 빠져 다음 메시지를 바로 칠 수 없었다.
      _inputFocus.requestFocus();
      if (_isSolo) unawaited(_askAssistant());
    } catch (error) {
      if (mounted) {
        // 보내지 못한 메시지는 입력창에 그대로 남겨 다시 보낼 수 있게 한다.
        final message = isNetworkError(error)
            ? '메시지를 보내지 못했어요. $networkErrorMessage'
            : '메시지를 보내지 못했습니다.';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// 혼자 쓰는 여행방에서 방금 보낸 메시지에 AI 여행 도우미가 답하게 한다.
  Future<void> _askAssistant() async {
    setState(() => _waitingForAssistant = true);
    try {
      await ref.read(chatServiceProvider).askAssistant(widget.roomId);
    } on AssistantException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('AI 답장을 받지 못했어요. 잠시 뒤 다시 시도해 주세요.')),
        );
      }
    } finally {
      if (mounted) setState(() => _waitingForAssistant = false);
    }
  }

  /// 채팅 도중 새로 들어온 멤버의 닉네임을 한 번만 다시 불러온다.
  void _refreshMembersFor(String userId) {
    if (_requestedMembers.add(userId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.invalidate(roomMembersProvider(widget.roomId));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final messages = ref.watch(roomMessagesProvider(widget.roomId));
    final members = ref.watch(roomMembersProvider(widget.roomId)).value ?? [];
    final nicknames = {for (final m in members) m.userId: m.nickname};
    final myId = ref.watch(currentUserIdProvider);
    final solo = ref.watch(roomProvider(widget.roomId)).value?.isSolo ?? false;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Icon(solo ? Icons.auto_awesome : Icons.chat_bubble_outline),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  solo ? aiAssistantName : '여행방 채팅',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              IconButton(
                tooltip: '채팅 닫기',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        const Divider(),
        if (solo)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              '보낸 메시지는 답장을 만들기 위해 외부 AI(Anthropic Claude)로 전송돼요. '
              '연락처나 계좌 같은 개인정보는 적지 마세요.',
              key: Key('assistant-notice'),
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
        Expanded(
          child: messages.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => const Center(child: Text('메시지를 불러오지 못했습니다.')),
            data: (list) {
              if (list.isEmpty && !_waitingForAssistant) {
                return Center(
                  child: Text(
                    solo
                        ? '언제, 어디로, 어떤 여행을 하고 싶은지 편하게 말해 보세요.'
                        : '첫 메시지를 보내 보세요.',
                    textAlign: TextAlign.center,
                  ),
                );
              }
              final typing = _waitingForAssistant ? 1 : 0;
              return ListView.builder(
                reverse: true,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: list.length + typing,
                itemBuilder: (context, index) {
                  if (index < typing) return const _AssistantTyping();
                  final message = list[list.length - 1 - (index - typing)];
                  if (message.isAssistant) {
                    return _MessageBubble(
                      message: message,
                      nickname: aiAssistantName,
                      isMine: false,
                      isAssistant: true,
                    );
                  }
                  final userId = message.userId;
                  final nickname = nicknames[userId];
                  if (nickname == null && userId != null) {
                    _refreshMembersFor(userId);
                  }
                  return _MessageBubble(
                    message: message,
                    nickname: nickname ?? '알 수 없음',
                    isMine: userId == myId,
                  );
                },
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              12,
              8,
              8,
              8 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('chat-input'),
                    controller: _input,
                    focusNode: _inputFocus,
                    maxLength: maxMessageLength,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(
                      hintText: '메시지 입력',
                      counterText: '',
                      isDense: true,
                    ),
                  ),
                ),
                IconButton.filled(
                  tooltip: '보내기',
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AssistantTyping extends StatelessWidget {
  const _AssistantTyping();

  @override
  Widget build(BuildContext context) {
    return const Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox.square(
              dimension: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            SizedBox(width: 8),
            Text('AI가 답장을 쓰는 중…'),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.nickname,
    required this.isMine,
    this.isAssistant = false,
  });

  final ChatMessage message;
  final String nickname;
  final bool isMine;
  final bool isAssistant;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final time =
        '${message.createdAt.hour.toString().padLeft(2, '0')}:${message.createdAt.minute.toString().padLeft(2, '0')}';
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: isMine
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            if (!isMine)
              Text(nickname, style: Theme.of(context).textTheme.labelSmall),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 280),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: isMine
                      ? colors.primary
                      : isAssistant
                      ? colors.secondaryContainer
                      : colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Text(
                    message.content,
                    style: TextStyle(
                      color: isMine
                          ? colors.onPrimary
                          : isAssistant
                          ? colors.onSecondaryContainer
                          : colors.onSurface,
                    ),
                  ),
                ),
              ),
            ),
            Text(time, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}
