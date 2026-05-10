# App Check 셋업 가이드

App Check은 Cloud Functions·Firestore·Storage 호출이 **실제 우리 앱에서 왔는지** 검증해
스크립트 공격으로부터 Anthropic API 비용을 보호합니다.

코드는 이미 main.dart에 통합되어 있고, **debug 빌드는 자동 디버그 토큰**, **release
빌드는 Play Integrity**로 동작하도록 분기돼 있습니다.

남은 일은 Firebase Console에서의 **등록·토큰 관리·강제(Enforcement) 토글**.

---

## 1. Firebase Console에서 앱 등록

1. https://console.firebase.google.com/project/fortune-app-13ca5/appcheck/apps 접속
2. **Android 앱**(`com.kcgkyg.fortune_app`) 행에서 **"App Check 사용"**
3. 제공자 선택: **Play Integrity** (debug provider도 추가로 사용 가능)
4. SHA-256 인증서 fingerprint 등록 — Play App Signing이 활성화되면 Play Console에서 자동 동기화

---

## 2. 디버그 토큰 등록 (개발 중)

debug 빌드를 실행하면 logcat에 다음과 같은 줄이 한 번 출력됩니다:

```
D/FirebaseAppCheck: Enter this debug secret into the allow list in the
                    Firebase Console for your project: abc123xxx-...
```

복사 후:
1. Firebase Console → App Check → Apps 탭 → 앱 행 우측 ⋮ → **Manage debug tokens**
2. **Add debug token** → 이름(예: "내 폰")·토큰 붙여넣기 → 저장

이 단계 안 해도 debug provider 자체는 토큰을 발급하지만, 콘솔에 등록 안 하면
강제(enforcement) 토글 ON 상태에선 함수 호출이 거부됩니다.

> 💡 강제 토글이 OFF면 디버그 토큰 등록 안 해도 모든 호출 통과 (지금 상태).

---

## 3. 강제(Enforcement) 토글 — 출시 후

**출시 직전엔 OFF로 두세요.** 강제 ON 상태에서:
- Play Integrity가 작동하려면 앱이 **Play Store 정식 출시**돼있고
- 사용자 폰이 **Play Protect 인증** 상태여야 함

내부 테스트·베타 단계에서 강제 ON하면 모든 호출이 막힐 수 있어요.

**출시 후 일주일 정도** Play Integrity 토큰이 정상적으로 들어오는지 모니터링 후 강제 ON:

1. Firebase Console → App Check → Cloud Functions 탭
2. `dailyFortune`, `analyzeFace` 각각 **"적용"** 토글 ON
3. Firestore·Storage도 같은 페이지에서 토글 가능

토글 ON 직후 토큰 거부율 모니터링 (App Check 대시보드의 "거부됨" 그래프).

---

## 4. 비용 보호 효과

App Check 강제 ON 시 공격 시나리오:

| 공격 | 강제 OFF | 강제 ON (현재) | 강제 ON (Play Integrity 작동 후) |
|---|---|---|---|
| 익명 UID 회전해 함수 무한 호출 | 차단 안 됨 | 차단 안 됨 | **거의 불가** (Play Protect 인증 필요) |
| 디컴파일 후 키·URL 추출 | 키 못 얻음 (서버에 있음) | 동일 | 동일 + Integrity 우회 필요 |
| Play Store 다운로드 후 정상 사용 | 통과 | 통과 | 통과 |

---

## 5. 모니터링 위치

- 함수 호출 거부율: Firebase Console → App Check → 메트릭
- Anthropic 비용: Anthropic Console → Usage 페이지
- AdMob 노출/수익: AdMob 콘솔 → Apps → 우리 앱
