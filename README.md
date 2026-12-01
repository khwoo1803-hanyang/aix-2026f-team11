# 여행 계획 — 함께 정하는 여행 플래너

> 여행을 직접 계획하는 사람이 친구와 함께 가든 혼자 가든, 대화 속 여행 조건을 AI로 한곳에 모으고 여행지 추천·투표·일정표를 통해 여행을 결정하도록 돕는 국내 여행 계획 앱

**배포 URL / Live URL:** https://khwoo1803-hanyang.github.io/aix-2026f-team11/ (웹 데모, `main`에 머지될 때마다 자동 배포)
**Android APK:** [Releases](https://github.com/khwoo1803-hanyang/aix-2026f-team11/releases)에서 `app-release.apk`를 받아 설치

<!-- TODO(김현우): 시연 GIF를 docs/img/demo.gif로 넣고 아래 줄 주석을 푼다 -->
<!-- ![시연](docs/img/demo.gif) -->

## 1. 문제 정의 / Problem Definition
- 사용자 / Users: 여행을 직접 계획하는 사람 (친구와 함께 가거나 혼자 가는 사람)
  - 함께 갈 때: 친구들과 여행을 정하면서 나온 복잡한 의견들을 깔끔하게 정리하고, 모두의 조건에 맞는 여행지를 추천받고 싶은 사람
  - 혼자 갈 때: 머릿속에만 있는 여행 조건을 정리해 줄 대화 상대가 필요하고, 그 조건에 맞는 여행지를 추천받고 싶은 사람
- 상황 / Situation: 여행 2~4주 전, 단체 채팅방에서 의견을 모으거나 혼자 블로그·SNS·지도 앱을 오가며 후보를 비교할 때
- 페인포인트 / Pain point: 친구들과 계획할 땐 단체방에 쌓인 의견을 누군가 일일이 정리해야 하고, 혼자 계획할 땐 같이 따져 볼 사람이 없어서, 결국 어디로 갈지 정하는 데 시간이 오래 걸린다
- 성공 기준 / Success criteria: 친구와 대화하든 AI 도우미와 대화하든, 따로 정리하지 않아도 대화한 내용이 여행 조건으로 모이고, 그 조건에 맞는 여행지를 추천받아 여행지와 일정을 정할 수 있다

### 주요 기능 / Features
- 여행방과 초대 코드, 실시간 채팅
- AI 조건 정리: 채팅에서 인원·날짜·출발지·이동수단·예산·활동을 뽑아 출처와 함께 보여 준다 (OpenAI)
- AI 여행지 추천: 정리된 조건과 투표 현황으로 국내 여행지 3곳과 추천 이유를 만든다 (Claude)
- 1대1 AI 대화 추천: "혼자 가요" 여행방에서는 AI가 대화 상대가 되어 빠진 조건을 묻고 여행 아이디어를 준다 (Claude)
- 여행지 투표와 확정
- 장소 후보함·일정표·지도: Google 장소 검색, AI 장소 추천(확정한 여행지 근처에서 조건에 맞는 곳 3개와 이유), 일차별 일정과 지도

## 2. 사용자 확인 / User Validation
인터뷰 3명 요지 / Summary of three interviews:
<!-- TODO(김현우): 인터뷰는 아직 하지 않았다 (docs/week-10.md). 진행한 뒤 요지를 적는다 -->
1.
2.
3.

## 3. 실행 방법 / How to Run

준비물: [Flutter](https://docs.flutter.dev/get-started/install) 3.47 이상, Chrome(웹) 또는 Android SDK(앱)

```bash
git clone https://github.com/khwoo1803-hanyang/aix-2026f-team11.git
cd aix-2026f-team11
flutter pub get

# env.example.json을 env.json으로 복사하고 Supabase 값 두 개를 채운다
cp env.example.json env.json

# 웹으로 실행
flutter run -d chrome --web-port 5180 --dart-define-from-file=env.json

# Android 기기·에뮬레이터로 실행
flutter run --dart-define-from-file=env.json

# 릴리스 APK 만들기 → build/app/outputs/flutter-apk/app-release.apk
flutter build apk --release --dart-define-from-file=env.json
```

필요한 환경변수 / Required environment variables (`env.json`, Git에서 제외됨):

| 이름 | 값 |
|---|---|
| `SUPABASE_URL` | Supabase 대시보드 → Project Settings → API의 Project URL |
| `SUPABASE_PUBLISHABLE_KEY` | 같은 화면의 publishable 키 (앱에 넣는 공개용 키) |

| `GOOGLE_MAPS_KEY` | 일정표 지도용 Maps 키 (웹 주소·앱으로 제한한 키) |

AI 키(`OPENAI_API_KEY`, `ANTHROPIC_API_KEY`)와 장소 검색 키(`GOOGLE_MAPS_API_KEY`)는 앱에 넣지 않고 Supabase Edge Functions의 Secrets에만 등록한다.

**백엔드를 새로 만들 때** (팀 공용 Supabase를 쓰면 필요 없음)
1. Supabase SQL Editor에서 `supabase/migrations/`의 파일을 이름 순서대로 실행한다.
2. Edge Functions에 `extract-conditions`, `recommend-destinations`, `chat-assistant`, `search-places`를 만들고 각 폴더의 `index.ts`를 붙여 넣는다.
3. Edge Functions Secrets에 `OPENAI_API_KEY`(조건 추출), `ANTHROPIC_API_KEY`(여행지 추천·1대1 AI 대화·AI 장소 추천), `GOOGLE_MAPS_API_KEY`(장소 검색)를 등록한다.

테스트: `flutter test`

## 4. 아키텍처 / Architecture

```mermaid
flowchart TB
  subgraph P["표현 계층 — Flutter 화면 (lib/app)"]
    direction LR
    A1[로그인·여행방 목록] --- A2[여행방]
    A2 --- A3[여행 조건] --- A4[AI 추천] --- A5[여행지 투표] --- A6[장소·일정표]
    A7[채팅창 · 오프라인 안내 띠]
  end
  subgraph L["로직 계층 — Riverpod (lib/providers, lib/services)"]
    direction LR
    B1[Provider<br/>실시간 스트림 구독] --> B2[Service<br/>입력 검증·오류 문구]
    B2 --> B3[오프라인 캐시<br/>shared_preferences]
  end
  subgraph D["데이터 계층 — Supabase"]
    direction LR
    C1[(Postgres + RLS<br/>여행방 멤버만 읽기·쓰기)]
    C2[Realtime<br/>변경 즉시 전달]
    C3[Edge Functions]
  end
  P --> L
  B2 --> C1
  C2 --> B1
  B2 --> C3
  C3 -->|채팅에서 조건 추출| O[OpenAI API]
  C3 -->|여행지 추천 · 1대1 AI 대화 · 장소 추천| CL[Claude API]
  C3 -->|장소 검색| G[Google Places API]
```

- 표현 계층 / Presentation: Flutter 화면. 여행방 → 조건 → AI 추천 → 투표 → 장소·일정 순서로 메뉴를 두고, 어느 화면에서든 오른쪽 아래 버튼으로 채팅창을 연다. 서버에 닿지 못하면 화면 위에 오프라인 안내 띠를 띄운다.
- 로직 계층 / Logic: Riverpod Provider가 Supabase 실시간 스트림을 구독하고, Service가 요청을 보내며 서버 오류를 한국어 안내 문구로 바꾼다. 받은 데이터는 기기에 저장해 오프라인에서도 마지막 여행방과 일정을 보여 준다.
- 데이터 계층 / Data: Supabase Postgres에 여행방·멤버·채팅·조건·여행지·투표·장소·일정을 저장하고, RLS로 여행방 멤버만 읽고 쓰게 한다. 변경은 Realtime으로 다른 멤버에게 바로 전달된다. AI 호출은 Edge Function에서만 하고 키는 서버에만 둔다.

## 5. 기술 스택과 선택 이유 / Tech Stack and Rationale

| 기술 | 선택 이유 |
|---|---|
| Flutter 3.47 + Dart | 코드 하나로 Android 앱과 웹 데모를 함께 만든다 |
| Riverpod | 화면과 데이터 로직을 나누고, 테스트에서 가짜 서비스로 쉽게 바꾼다 |
| Supabase (Postgres, Auth, Realtime, Edge Functions) | 여러 명이 같은 일정표를 동시에 고치는 기능에 실시간 동기화가 필요하고, 행 단위 보안(RLS)으로 여행방 멤버만 데이터를 보게 할 수 있다. 처음 계획한 Firebase는 서버 함수(Cloud Functions)에 종량제 전환과 카드 등록이 필요했는데, Supabase Edge Functions는 무료 요금제에 포함돼 바꿨다 |
| OpenAI API (`gpt-4.1-mini`) | 채팅에서 날짜·인원·예산 같은 조건을 구조화된 값으로 뽑는다 |
| Claude API (`claude-opus-5-5`) | 정리된 조건과 투표 현황을 보고 국내 여행지 3곳과 추천 이유를 만들고, 혼자 가는 여행방에서는 1대1 대화 상대가 되며, 검색된 장소 중 조건에 맞는 곳을 골라 준다 |
| Google Maps Platform (Places API, Maps JS/Android) | 장소 이름·주소·좌표를 검색하고 일정표에 지도를 그린다. 검색 키는 서버에만 두고, 지도 키는 웹 주소·앱으로 제한한다 |
| GitHub Actions + Pages | `main`에 머지하면 테스트 후 웹 데모를 자동 배포한다 |

## 6. 팀 구성 / Team

팀명: 패트와매트

| 이름 Name | 담당 영역 Area | 주요 이슈 Issues |
|---|---|---|
| 김현우 | 프론트엔드·문서 | #2 로그인과 여행방 생성, #4 실시간 채팅, #6 조건 확인·수정, #8 여행지 투표, #9 장소 검색·일정표 지도, #12 APK와 README, 1대1 AI 대화 추천 |
| 박영욱 | 백엔드·데이터 | #1 데이터 스키마와 보안 규칙, #3 초대 코드, #5 채팅 조건 추출, #7 여행지 추천, #10 공동 일정표, #11 세션 복구와 예외 처리, AI 장소 추천 |

## 7. 라이선스 / License
MIT — 선택 이유 / Why: <!-- TODO(팀): 선택 이유를 적는다 -->
