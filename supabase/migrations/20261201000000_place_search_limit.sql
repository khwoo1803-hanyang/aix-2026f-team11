-- Google 장소 검색 (활동지 #9)
-- search-places 함수가 여행방별 하루 검색 횟수를 세도록 ai_requests에 'place_search' 종류를 추가한다.
-- (Places API 무료 사용량을 넘지 않게 하기 위한 장치)

alter table public.ai_requests drop constraint ai_requests_kind_check;
alter table public.ai_requests
  add constraint ai_requests_kind_check
  check (kind in ('extract_conditions', 'recommend', 'place_search'));
