# 13주차 활동지 / Week 13 Worksheet

**배포와 문서화 / Deployment and documentation**

- 작성일 / Date: 
- 참여자 / Present: 
- 결과보고서 / Report chapter: 7장 검증과 실행 환경
- 최종 반영 / Feeds into: 제출물 ② ③ / Submissions ② ③

---

## 실행 방식 / How it runs

로컬 실행 / 배포 중 무엇인가, 그 이유는?
*Local run or deployed? Why?*

배포와 로컬 실행을 함께 쓴다.
- 웹 데모: `main`에 머지되면 GitHub Actions가 테스트 후 GitHub Pages에 올린다. 설치 없이 링크만으로 여러 명이 같은 여행방에 들어가 실시간 공동 편집을 시연할 수 있어서다.
- Android: 릴리스 APK를 GitHub Releases에 올려 새 기기에 설치한다. 실제 사용 환경(휴대폰)에서 확인하기 위해서다.
- 백엔드는 팀 공용 Supabase 프로젝트(DB, 인증, 실시간, Edge Functions)를 쓴다.


## 공개 URL (선택·가점) / Public URL (optional, bonus)

https://khwoo1803-hanyang.github.io/aix-2026f-team11/


## 비밀 정보 처리 / Secret handling

- [x] 환경변수 분리 Env vars — 앱 설정은 `env.json`(`--dart-define-from-file`), AI 키는 Supabase Edge Functions Secrets, 웹 배포용 값은 GitHub 저장소 Secrets
- [x] .gitignore — `env.json` 제외, `env.example.json`만 커밋
- [x] 커밋 이력에 키 없음 No key in history — 전체 브랜치 이력에서 `env.json`이 커밋된 적 없고, Supabase·OpenAI·Anthropic 키 형식의 문자열이 없음을 확인 (2026-11-30)

## 타 팀원 PC에서 README만으로 실행 / Ran elsewhere using README only

- [ ] 성공 Success  → 보완 Fixes:

## README 완성도 / README completeness

- [x] 문제정의 Problem
- [ ] 사용자 Users — 인터뷰 요지 미작성 (인터뷰 진행 후 작성)
- [x] 실행방법 How to run
- [x] 아키텍처 Architecture
- [x] 팀원 Team

---

> 수업 종료 시 커밋하세요 / Commit this at the end of class
> `git add docs/week-13.md && git commit -m "docs: 13주차 활동지 작성"`
