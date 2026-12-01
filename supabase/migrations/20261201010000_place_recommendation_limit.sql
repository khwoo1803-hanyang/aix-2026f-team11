alter table public.ai_requests drop constraint ai_requests_kind_check;
alter table public.ai_requests
  add constraint ai_requests_kind_check
  check (kind in ('extract_conditions', 'recommend', 'place_search', 'recommend_places'));
