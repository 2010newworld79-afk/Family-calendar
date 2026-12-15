# 우리 가족 캘린더

가족 일정 공유와 Google Calendar 양방향 동기화를 목표로 하는 웹앱입니다.

## 현재 저장소 상태
- 기존 단일 HTML 프로토타입을 기반으로 개발합니다.
- 이번 브랜치에서는 가족 일정 데이터베이스의 기본 스키마와 배포 준비 문서를 추가합니다.
- Supabase 프로젝트 연결 전에는 기존 브라우저 로컬 저장 방식만 동작합니다.
- Google Calendar 양방향 동기화는 OAuth 동의 화면, Google Calendar API 활성화, 서버 측 토큰 보관 및 동기화 작업이 설정된 뒤 활성화됩니다.

## 기술 구성 목표
- 웹: Next.js / TypeScript (후속 전환)
- DB 및 로그인: Supabase Auth + Postgres + Realtime
- Google 연동: Google Calendar API (서버 측 OAuth)
- 배포: Vercel
- 소스: GitHub

## Supabase 준비
1. Supabase에서 프로젝트를 생성합니다.
2. SQL Editor에서 `supabase/schema.sql`을 실행합니다.
3. Authentication에서 이메일 로그인과 Google Provider를 설정합니다.
4. 프로젝트 URL과 anon/publishable key를 Vercel 환경변수에 등록합니다.
   - `NEXT_PUBLIC_SUPABASE_URL`
   - `NEXT_PUBLIC_SUPABASE_ANON_KEY`
5. Google OAuth Client ID/Secret은 서버 전용 환경변수로만 보관합니다. 브라우저 코드에 Secret이나 Service Role Key를 넣지 마세요.

## Google Calendar 양방향 동기화 설계
- 앱 일정 생성/수정/삭제는 DB를 기준 데이터로 저장합니다.
- Google에서 가져온 일정은 `source='google'`과 Google event ID로 중복을 방지합니다.
- 동기화는 Google Calendar API의 incremental sync token을 사용합니다.
- 동시 수정 충돌은 마지막 수정 시각만으로 자동 덮어쓰지 않고, 충돌 상태를 표시해 사용자가 선택하도록 설계합니다.
- Google refresh token은 브라우저에 저장하지 않습니다. 서버 측 암호화 저장 및 연결 해제 시 폐기를 구현해야 합니다.

## 배포
Vercel에서 이 저장소를 Import한 뒤 Framework Preset을 확인하고 배포합니다. Supabase/Google 환경변수와 OAuth redirect URL을 먼저 설정해야 실제 가족 간 공유 및 Google 동기화가 가능합니다.
