-- AI 장소 추천 (search-places의 mode: "recommend")
-- search-places 함수가 여행방별 하루 AI 장소 추천 횟수를 세도록 ai_requests에 'recommend_places' 종류를 추가한다.
-- 1대1 AI 대화(assistant_chat)를 포함해 지금까지의 종류를 모두 유지한다.

alter table public.ai_requests drop constraint ai_requests_kind_check;
alter table public.ai_requests
  add constraint ai_requests_kind_check
  check (kind in ('extract_conditions', 'recommend', 'place_search', 'assistant_chat', 'recommend_places'));
