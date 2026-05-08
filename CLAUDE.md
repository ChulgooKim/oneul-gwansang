# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

AI 관상 분석 + 일일 운세 앱 (한국 시장 MVP). 광고(AdMob) 수익 모델. Flutter + Firebase + Claude API.

차별화 후크: **카메라로 얼굴 → AI 관상 분석 → 그 결과 기반 맞춤 일일 운세**. 매일 재방문(광고 노출) + 결과 캡처 공유(바이럴) 두 축이 핵심.

## Common commands

```bash
flutter pub get              # deps install
flutter analyze              # static analysis (must be clean before commit)
flutter test                 # unit/widget tests
flutter run                  # dev run (connect Android device or emulator first)
flutter build apk --release  # release APK for Play Store
flutter pub outdated         # check for dependency updates
```

Single test: `flutter test test/path/to/file_test.dart -p name`.

## Architecture

**Feature-first layout.** Each user-facing feature owns its screen + state. Cross-cutting concerns live in `core/` and `shared/`.

```
lib/
├── main.dart                   # Entry: Firebase + AdMob init, ProviderScope
├── app.dart                    # MaterialApp.router + theme
├── core/
│   ├── router/app_router.dart  # go_router config (Riverpod-provided)
│   └── theme/app_theme.dart    # 다크 + 보라/금 톤 (운세 앱 분위기 + MZ 위트)
├── features/
│   ├── splash/                 # 프로필 존재 여부로 라우팅 분기
│   ├── onboarding/             # 생년월일/성별 입력 (최초 1회)
│   ├── home/                   # 일일 운세 (재방문 진입점)
│   ├── camera/                 # 얼굴 사진 촬영/선택
│   └── result/                 # 관상 분석 결과 + 공유 카드
└── shared/
    ├── models/                 # UserProfile 등 데이터 클래스
    └── services/               # SharedPreferences, Cloud Functions wrapper
```

```
functions/                      # Firebase Cloud Functions (TypeScript, Node 22)
├── src/index.ts                # Callable functions (region: asia-northeast3)
├── package.json
└── tsconfig.json               # outDir: lib/ (gitignored)
```

**State management**: Riverpod (`flutter_riverpod`). 모든 의존성(라우터, 서비스)은 Provider로 주입.

**Routing**: go_router. 라우터는 Riverpod Provider로 expose해서 향후 인증 상태에 따라 redirect 분기 가능하게 설계.

## Critical conventions

### 보안 — API 키는 클라이언트에 두지 않는다
Claude API 호출은 **반드시 Firebase Functions 경유**. 앱 빌드에 키가 들어가는 순간 디컴파일로 노출됨.
- 사용자 디바이스 → Firebase Functions → Anthropic API
- Functions에서 rate limiting + 입력 검증

### 얼굴 사진은 임시 저장만
개인정보 보호법 준수. Firebase Storage에 업로드 → Functions에서 분석 → 즉시 삭제. Firestore에는 분석 결과(텍스트)만 저장.

### 광고 ID는 환경 분리
- Dev: AdMob 테스트 광고 ID (`ca-app-pub-3940256099942544/...`)
- Prod: 실제 광고 ID (Play Store 출시 시 교체)
- 잘못 섞이면 AdMob 계정 정지 위험.

### 광고 모델 친화적 결정
새 기능 추가 시 두 가지 체크:
1. **재방문/체류 시간 ↑ 인가** (광고 노출 기회)
2. **AI API 비용이 광고 수익을 잡아먹지 않는가** (분석 결과는 캐싱)

## Firebase 연동

연결 완료. 프로젝트: `fortune-app-13ca5` (Android only).

설정 재생성이 필요하면 (예: 패키지명 변경 시):
```bash
flutterfire configure --project=fortune-app-13ca5 --platforms=android --yes
```

`lib/firebase_options.dart`와 `android/app/google-services.json`은 자동 생성물이지만 **커밋한다** (앱 식별자일 뿐, 보안 시크릿이 아님). 진짜 시크릿(서비스 계정 키, Claude API 키)은 `.gitignore`에 의해 차단됨.

### Cloud Functions (asia-northeast3)

```bash
cd functions && npm run build         # TypeScript 컴파일
cd functions && npm run deploy        # Firebase 배포 (Blaze 플랜 필요)
firebase functions:log                # 실시간 로그 확인
firebase functions:secrets:set ANTHROPIC_API_KEY  # API 키 안전 등록
```

**서울 리전(`asia-northeast3`) 고정** — 한국 사용자 latency 최적화. Flutter 측에서도 `FirebaseFunctions.instanceFor(region: 'asia-northeast3')`로 호출.

## Android 패키지

- `applicationId`: `com.kcgkyg.fortune_app` (Play Store 출시 후 변경 불가)
- 최소 SDK: Flutter 기본값 (Android 21+)
