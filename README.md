# 여행 계획 — 함께 정하는 여행 플래너

> 친구들과 국내 여행을 함께 계획하는 대학생이, 단체 채팅에 흩어진 조건과 의견을 한곳에 모아 여행지와 일정을 빨리 함께 정하도록 돕는 앱

**배포 URL / Live URL:** https://khwoo1803-hanyang.github.io/aix-2026f-team11/ (웹 데모, `main`에 머지될 때마다 자동 배포)
**Android APK:** [Releases](https://github.com/khwoo1803-hanyang/aix-2026f-team11/releases)에서 `app-release.apk`를 받아 설치

<!-- TODO(김현우): 시연 GIF를 docs/img/demo.gif로 넣고 아래 줄 주석을 푼다 -->
<!-- ![시연](docs/img/demo.gif) -->

## 1. 문제 정의 / Problem Definition
- 사용자 / Users: 친구들과 국내 여행을 함께 계획하는 대학생 그룹
- 상황 / Situation: 단체 채팅방에서 여행지, 날짜, 예산, 이동수단을 정할 때
- 페인포인트 / Pain point: 조건과 의견이 긴 대화에 흩어져 누가 무엇을 원했는지 다시 찾아야 하고, 결론이 나지 않아 정리를 한 사람이 떠안는다
- 성공 기준 / Success criteria: 여러 사람의 의견을 한곳에 모아 더 빠르게 여행지와 일정을 함께 결정한다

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

AI 키(`OPENAI_API_KEY`, `ANTHROPIC_API_KEY`)는 앱에 넣지 않고 Supabase Edge Functions의 Secrets에만 등록한다.

**백엔드를 새로 만들 때** (팀 공용 Supabase를 쓰면 필요 없음)
1. Supabase SQL Editor에서 `supabase/migrations/`의 파일을 이름 순서대로 실행한다.
2. Edge Functions에 `extract-conditions`, `recommend-destinations`를 만들고 각 폴더의 `index.ts`를 붙여 넣는다.
3. Edge Functions Secrets에 `OPENAI_API_KEY`(조건 추출), `ANTHROPIC_API_KEY`(여행지 추천)를 등록한다.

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
  C3 -->|조건 기반 여행지 추천| CL[Claude API]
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
| Claude API (`claude-opus-5-5`) | 정리된 조건과 투표 현황을 보고 국내 여행지 3곳과 추천 이유를 만든다 |
| GitHub Actions + Pages | `main`에 머지하면 테스트 후 웹 데모를 자동 배포한다 |

## 6. 팀 구성 / Team

팀명: 패트와매트

| 이름 Name | 담당 영역 Area | 주요 이슈 Issues |
|---|---|---|
| 김현우 | 프론트엔드·문서 | #2 로그인과 여행방 생성, #4 실시간 채팅, #6 조건 확인·수정, #8 여행지 투표, #9 장소 검색, #12 APK와 README |
| 박영욱 | 백엔드·데이터 | #1 데이터 스키마와 보안 규칙, #3 초대 코드, #5 채팅 조건 추출, #7 여행지 추천, #10 공동 일정표, #11 세션 복구와 예외 처리 |

## 7. 라이선스 / License
MIT — 선택 이유 / Why: <!-- TODO(팀): 선택 이유를 적는다 -->
