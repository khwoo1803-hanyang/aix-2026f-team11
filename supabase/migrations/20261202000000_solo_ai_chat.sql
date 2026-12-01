-- 혼자 쓰는 여행방의 AI 여행 도우미 채팅
-- 예상 인원이 1명인 여행방(혼자 가요)에서는 chat-assistant 함수가 AI 답장을 messages에 남긴다.
-- AI 메시지는 sender = 'assistant', user_id = null 이고, 서버(service role)만 쓸 수 있다.

-- 1. messages: 보낸 쪽 구분 -------------------------------------------------

alter table public.messages
  add column sender text not null default 'user' check (sender in ('user', 'assistant'));

alter table public.messages alter column user_id drop not null;

alter table public.messages
  add constraint messages_sender_user_check
  check ((sender = 'user' and user_id is not null) or (sender = 'assistant' and user_id is null));

-- 멤버는 본인 이름의 사람 메시지만 쓸 수 있다. (AI 메시지를 꾸며 넣지 못하게)
drop policy "멤버만 본인 이름으로 메시지 작성" on public.messages;
create policy "멤버만 본인 이름으로 메시지 작성"
  on public.messages for insert to authenticated
  with check (
    sender = 'user'
    and user_id = (select auth.uid())
    and public.is_room_member(room_id)
  );

-- 2. AI 호출 기록에 'assistant_chat' 종류 추가 ------------------------------

alter table public.ai_requests drop constraint ai_requests_kind_check;
alter table public.ai_requests
  add constraint ai_requests_kind_check
  check (kind in ('extract_conditions', 'recommend', 'place_search', 'assistant_chat'));
