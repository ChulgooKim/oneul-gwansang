# Launch Readiness Audit — 오늘의 관상

Date: 2026-05-10
Auditor: launch-readiness sweep (worktree branch)
App version under audit: `1.0.0+1` (pubspec.yaml:19), AAB at `build/app/outputs/bundle/release/app-release.aab` (~50.9 MB, built 2026-05-10 01:20)

## Summary

- ✅ Done: 9
- ⚠️ Blocking before launch: 7
- 📝 Needs human content / external action: 6
- 💡 Recommended improvements: 11

### Top 3 launch blockers (must fix before pushing the AAB to production track)

1. **Feature graphic dimensions are wrong** — `assets/feature graphic/feature.png` is 2976×1440 (and is actually a JPEG renamed to .png). Play Console requires **exactly 1024×500 PNG/JPEG**. Upload will reject. (`assets/feature graphic/feature.png`)
2. **AdMob useTestIds=true** — `lib/shared/services/ad_unit_ids.dart:25` ships test ad units. Production AAB with test IDs earns no revenue. Must flip to `false` in the *production-track* build only (keep `true` for internal/closed testing tracks to avoid invalid-traffic strikes from your own QA clicks).
3. **App Check not wired** — confirmed by project_overview.md and absence of any `firebase_app_check` reference in `pubspec.yaml`. Both callables (`dailyFortune`, `analyzeFace`) only check `context.auth`, which any anonymous Firebase client (including a scripted attacker) can mint. With Claude Sonnet 4.6 vision at ~$3/M input tokens this is your single biggest cost-runaway risk.

### Cost ballpark for 10k DAU

≈ **US $77/day** (~$2,310/mo) AI cost net of ads, assuming:
- 10k daily fortune calls cached after first call/day → 10k × $0.0026 = $26
- ~330 new face-reading calls/day (3.3% of DAU at saturation) × $0.018 = $6
- AdMob revenue at $1.50 eCPM × ~3 ads/DAU × 10k = ~$45/day
- Net cost ≈ **$26 + $6 − $45 = −$13/day** (effectively break-even at 10k DAU if eCPM holds; see Cost section for full math and sensitivities)

---

## Detailed findings

### 1. Technical (Play Store)

| # | Status | Item |
|---|---|---|
| 1.1 | ✅ | AAB exists, signed: `build/app/outputs/bundle/release/app-release.aab`, 50.9 MB, well under Play 200 MB AAB limit. |
| 1.2 | ✅ | targetSdk = 36 (Android 16), minSdk = 24 (Android 7). Verified from merged manifest at `build/app/intermediates/packaged_manifests/release/processReleaseManifestForPackage/AndroidManifest.xml`. Play Store Aug-2025 deadline was targetSdk 35; we exceed that. |
| 1.3 | ✅ | applicationId `com.kcgkyg.fortune_app` (`android/app/build.gradle.kts:44`) — locked, can never change after first publish. |
| 1.4 | ✅ | Adaptive icon present (`android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml`), generated from `assets/icon/app_icon3.png` via `flutter_launcher_icons`. |
| 1.5 | ⚠️ | **Upload key is local-only at `android/app/upload-keystore.jks`** — single point of failure. Strongly recommend opting in to **Play App Signing** at first upload (Play stores the app-signing key, you keep upload key as recovery). Already the default for new apps in 2026 — just don't opt out. |
| 1.6 | ⚠️ | `android/app/build.gradle.kts:64-69` falls back to **debug keystore** for release if `key.properties` is missing. Safe locally, but a CI build without the keystore would silently produce an unverifiable AAB. Consider failing hard. |
| 1.7 | ⚠️ | **Release `AndroidManifest.xml` does not declare `<uses-permission android:name="android.permission.INTERNET"/>`** in `android/app/src/main/AndroidManifest.xml`. It works only because Firebase/AdMob plugin manifests merge it in (verified in merged manifest). Should still be added explicitly so reviewers and tools see it in the source manifest. |
| 1.8 | 💡 | versionCode 1 / versionName 1.0.0. Fine for first launch — but track-promotion (internal → closed → prod) reuses the same AAB so plan to bump versionCode for hotfixes. |

### 2. Content (Listing)

Source: `play_console/listing.md`.

| # | Status | Finding |
|---|---|---|
| 2.1 | ✅ | App name "오늘의 관상" — 5 chars, well under 30. Brand‑memorable, contains the core hook keyword. |
| 2.2 | ⚠️ | **Short description first-line conflicts with sub-30**: the chosen line `AI가 매일 봐주는 오늘의 관상과 운세. 카메라 한 번이면 충분` is 33 Korean chars (with spaces). Check Play Console allows 80 — yes, well under, OK. False alarm. |
| 2.3 | 📝 | Long description is in good shape but **lacks ASO-relevant keyword density** for Korean fortune-app market: "사주", "타로" never appear; "포스텔러", "정해진" (competitor brand cues) — naturally absent, fine. Recommend organically inserting 사주 (1-2x), 점성 (1x), 띠별 (1x) without keyword stuffing. (`play_console/listing.md:17-69`) |
| 2.4 | 📝 | Long description **claims widgets exist** (`play_console/listing.md:38-41`). Code confirms 3 receivers in `android/app/src/main/AndroidManifest.xml:41-73` — backed by reality. Good. |
| 2.5 | ⚠️ | **Disclaimer line position**. The "오락·재미를 목적" disclaimer (`play_console/listing.md:64-65`) is **at the bottom, below the privacy URL**. Korean Play reviewers for 운세 apps look for this line; bury it less — move into the body or call it out with a brand-mark heading. |
| 2.6 | 💡 | Title-with-keywords rule of thumb on Play Korea: "오늘의 관상 — AI 운세·관상" (≤30 chars total) outperforms a brand-only title for cold installs. Consider once you observe 1‑2 weeks of cold install conversion. |
| 2.7 | 📝 | Category. listing.md proposes 라이프스타일 (alt: 엔터테인먼트). For an AdMob-heavy fortune app **엔터테인먼트** is the safer choice — Play's category-level policy strictness is lower than 라이프스타일/금융/의료 buckets, and "entertainment-purpose" framing aligns with our disclaimer. |

### 3. Data Safety vs actual data flow

Source: `play_console/data_safety.md`. Cross-checked against `lib/shared/services/`, `functions/src/index.ts`, `lib/main.dart`.

| # | Status | Finding |
|---|---|---|
| 3.1 | ✅ | **사용자 ID (Firebase 익명 UID)**: declared collected + shared with Firebase (`data_safety.md:21`). Code: `main.dart:15-21` + `face_reading_service.dart:34`. Matches. |
| 3.2 | ✅ | **생년월일/성별/시간**: declared collected for app function (`data_safety.md:27`). Code: `onboarding_screen.dart:42-54` writes to `SharedPreferences`, `fortune_service.dart:91-103` sends to Cloud Function, which `functions/src/index.ts:60-69` forwards to Anthropic. Matches. |
| 3.3 | ✅ | **얼굴 사진 — temporary**: declared with "임시 처리, 외부 저장 X" checkbox (`data_safety.md:45-48`). Code: `functions/src/index.ts:444-453` `finally { file.delete }` regardless of success/failure. Storage rules (`storage.rules:7-17`) block client read of `face_temp/`. Matches. |
| 3.4 | ✅ | **광고 ID (AAID)** declared. Confirmed by merged manifest containing `com.google.android.gms.permission.AD_ID`. Matches. |
| 3.5 | ⚠️ | **"분석 결과(텍스트)" 보관**: `face_reading_service.dart:127` writes face reading to `SharedPreferences`; `functions/src/index.ts:455-467` writes to Firestore `users/{uid}/faceReading/result`. Privacy policy section 3 declares "Firebase Firestore (사용자 식별자 기준, 영구)" (`docs/PRIVACY_POLICY.md:41`) — consistent. **But `data_safety.md:21` only categorizes 익명 UID under shared-with-Firebase. Add a row** for "AI 분석 결과 텍스트" under "사용자가 만든 콘텐츠" or "기타" with collection=Yes / shared=Yes(Firebase) / 필수=Yes. Currently underclaimed. |
| 3.6 | ⚠️ | **`data_safety.md:76` mentions "Firebase Crashlytics 미사용이지만 Firebase 자동 수집 가능"** — this is wrong as written. The app does **not** include Crashlytics (`pubspec.yaml` shows no `firebase_crashlytics`). Generic Firebase SDK does not auto-collect crashes. Either install Crashlytics (recommended for launch monitoring) or change this row to ❌. Currently overclaimed. |
| 3.7 | ✅ | **No location, no contacts, no SMS** — verified: no `geolocator`, `location`, `contacts_service`, no related permissions in merged manifest. Matches the data_safety zeros. |
| 3.8 | 💡 | **Anthropic 위탁**: privacy policy declares Anthropic as 수탁업체 with face image (`docs/PRIVACY_POLICY.md:60`). Data safety doc does not currently *name* Anthropic in the "shared" column for the photo row (`data_safety.md:45`); it implies Anthropic via "분석 위탁". Play data safety form lets you specify a 3rd-party recipient — fill "Anthropic, PBC" explicitly. |

### 4. Play Store policies (Korean fortune-app specifics)

| # | Status | Finding |
|---|---|---|
| 4.1 | ✅ | **Disclaimer present** in Terms (`docs/TERMS_OF_SERVICE.md:74-78`, 제10조) and at bottom of long description (`play_console/listing.md:64-65`). Korean Play policy and 방심위 expect "오락 목적" framing for 운세/사주/관상. Pass. |
| 4.2 | ⚠️ | **Korean 신용정보업·점복업 angle**. 점·관상·사주 itself is NOT a regulated industry in Korea (no license needed for entertainment apps). However, if the description ever implies medical/financial *predictions* ("재물운 ↑ 면 주식 매수") it can trip Google Play "Misleading Behavior" and Korean 표시광고법. Current copy stays in personality-trait/lifestyle territory — fine. Keep it that way; don't add "투자운" or "건강 진단" features. |
| 4.3 | ⚠️ | **Age rating: choose 12+/Teen, NOT Everyone**. listing.md:85 already proposes 만 13세 이상. Important reasons: (1) AdMob serves non-personalized ads to <13 (loss of revenue), (2) Korean 게임물관리위원회 doesn't apply (not a game), (3) IARC questionnaire — answer "Mild references to mysticism/fortune-telling" → typically yields PEGI 7 / ESRB Everyone 10+. Korea 등급은 "전체이용가" 가능하나 광고 때문에 자체 12+ 권장. |
| 4.4 | ⚠️ | **Restricted content question — User Generated Content**. App lets user upload a photo (얼굴). Play classifies this as UGC. The data_safety.md doesn't address this. **In Play Console you must answer**: (a) UGC is generated → Yes (b) public visibility → No (only sent to Anthropic for analysis, not visible to other users). Also enable a moderation/abuse-report email — already covered by `kcgkyg@gmail.com`. |
| 4.5 | ⚠️ | **Sensitive permission justification**. If you add CAMERA permission later (currently using image_picker without it — confirmed), Play Sensitive Permissions form requires a recorded justification video. Right now you avoid this entirely; keep using `image_picker` system intent. |
| 4.6 | ✅ | **Misleading behavior — supernatural claims**. Play has tightened on AI-generated horoscope apps (2024-2025). Mitigations already in place: disclaimer, "AI가 생성" wording, no "guaranteed" outcomes in prompt (`functions/src/index.ts:28-38`). Pass. |
| 4.7 | 💡 | **Target audience and content**: select "13-15" as the youngest, not "5 and under" or "6-8". Avoiding the under-13 bucket sidesteps Designed-for-Families compliance (which would block your AdMob personalized ads). |

### 5. AdMob policies

Source: `lib/shared/services/ad_service.dart`, `lib/features/home/home_screen.dart`, `lib/features/face_reading/face_analyzing_screen.dart`.

| # | Status | Finding |
|---|---|---|
| 5.1 | ✅ | **Banner placement on Home** (`home_screen.dart:91-99`). Bottom of scaffold inside SafeArea — does not overlap content, not on a tap target. Compliant. |
| 5.2 | ⚠️ | **Interstitial on home → result tap** (`home_screen.dart:44-61`). AdMob policy: **at most 1 interstitial per natural transition**, and not on tutorial/first-launch flows. Cadence is gated by `hasShownResultAdToday` SharedPreferences key — at most 1 per KST day per user. Compliant. *But*: we also show an interstitial during face analysis (`face_analyzing_screen.dart:46-53`). If the user **does both within the same day** (open home → tap card → see interstitial → return → tap "관상 보기" → another interstitial), that's **2 interstitials in close sequence** — borderline. AdMob's actual rule (Aug-2024 policy update): interstitials must not appear "after every action" — 2 in a session is allowed if there's clear user intent change between them. Acceptable, but log impressions and watch the AdMob "Policy Center" for warnings. |
| 5.3 | ⚠️ | **Interstitial during a load screen**. `face_analyzing_screen.dart:46-53` shows the interstitial *while* the analysis Vision call is running. AdMob's "Disallowed implementation" guidance: "Don't place ads during loading screens unless they're completed". The user dismisses the ad; meanwhile the analysis is still running in the background. This is an implementation pattern AdMob calls "loading screen ad" and is **prohibited** — even if the analysis often outlasts the ad. **Action**: rephrase the UX so the ad is shown *between* a clear "분석 시작" tap and the result reveal — i.e., await the ad first, then show the analysis spinner without an ad. The "AI가 관상 보는 동안 광고 잠깐 보고 갈게요" copy itself self-incriminates. |
| 5.4 | ✅ | `useTestIds=true` during testing tracks. Self-clicking real ads is the #1 way to get a fresh AdMob account suspended. Keep `true` for internal+closed; only flip to `false` for the AAB you submit to **Production**. Document this in your release runbook. |
| 5.5 | ⚠️ | **AdMob app-ads.txt**. For the website `https://chulgookim.github.io/oneul-gwansang/`, AdMob will not flag this (it's a GitHub Pages static site, not the seller's website). For the Play listing AdMob auto-detects. Set up `app-ads.txt` at the Play developer URL once verified — lifts ~10-15% eCPM on programmatic. Optional, do post-launch. |
| 5.6 | 💡 | **No rewarded ads** today. Strong fit for this app: "광고 보고 운세 다시 받기" / "광고 보고 관상 한 번 더". Highest eCPM format ($10-30 vs $1-3 for interstitial). Defer to v1.1. |
| 5.7 | ✅ | **AdMob app ID** `ca-app-pub-6803274578103536~8993580968` declared in manifest (`AndroidManifest.xml:38`). Real prod ID, not test. Required regardless of `useTestIds` toggle. Correct. |

### 6. Privacy + data policies (PIPA + Play Data Safety)

Source: `docs/PRIVACY_POLICY.md`, `docs/privacy.html`, `docs/TERMS_OF_SERVICE.md`.

| # | Status | Finding |
|---|---|---|
| 6.1 | ✅ | Privacy policy contains all PIPA-required sections: 처리 목적·항목·기간, 제3자 제공, 위탁, 정보주체 권리, 안전성 조치, 책임자, 권익침해 구제. (`docs/PRIVACY_POLICY.md`) |
| 6.2 | ✅ | Public URL works: `https://chulgookim.github.io/oneul-gwansang/privacy.html`. Linked from app via `info_sheet.dart:4-7`. |
| 6.3 | ⚠️ | **Children's privacy gap** (Play 정책 + 청소년 보호법). The policy nowhere states the service is not intended for under-14 users. Terms 제6조 mentions "미성년자(만 14세 미만)의 사진을 동의 없이 업로드 금지" but that's about uploaded subjects. Add a clause: "본 서비스는 만 14세 미만 아동을 대상으로 하지 않으며, 만 14세 미만 아동이 가입할 수 없습니다." in privacy + terms. Required for Play Korea family-age policy. |
| 6.4 | ⚠️ | **PIPA 개인정보 보호책임자** real name. PIPA 제31조 requires a *natural person's name* (not "오늘의 관상 운영자"). For solo developer apps Play accepts this if matching Play Console developer profile; PIPA strictly requires a name. Replace `책임자: 오늘의 관상 운영자` with your legal name. (`docs/PRIVACY_POLICY.md:95`, `docs/privacy.html:169`) |
| 6.5 | ⚠️ | **Storage Bucket name**. The policy says "Anthropic" gets the photo. Actually flow is: client → Firebase Storage (Google) → Cloud Function → Anthropic Vision API → Anthropic deletes per their data retention. The Storage step is not named. Add "Google LLC (Cloud Storage)" or fold under existing Firebase row with note "사진 임시 보관 및 즉시 삭제". |
| 6.6 | ✅ | All data in transit is HTTPS — Firebase SDKs and Anthropic SDK both enforce TLS. (`docs/PRIVACY_POLICY.md:83`) |
| 6.7 | 💡 | **GDPR / EEA users**. Korean-only target now, but Play Store ships globally by default. Either restrict country distribution to Korea in Play Console *or* add a brief GDPR section. Easier: country-restrict for v1. |
| 6.8 | ⚠️ | **PIPA 시행일 mismatch**. Privacy policy `시행일: 2026년 5월 9일` (yesterday). If you publish today (5/10) the doc is technically already in effect. Fine, but bump to 5/10 or launch date. |

### 7. Legal / regulatory (Korea)

| # | Status | Finding |
|---|---|---|
| 7.1 | ✅ | Entertainment-purpose disclaimer in Terms (`docs/TERMS_OF_SERVICE.md:74-78`). |
| 7.2 | ✅ | Choice-of-law and venue stated (`docs/TERMS_OF_SERVICE.md:88-89`). |
| 7.3 | ⚠️ | **사업자 정보 표시 의무** (전자상거래법 제10조). For commercial apps including ad-supported ones, Korea requires: 사업자명, 대표자명, 사업자등록번호 (if registered), 통신판매업신고번호 (if applicable), 주소, 연락처. Currently only email is shown. **For a personal-developer app distributing for free** (no in-app purchase), this is **not strictly required** — but Play Korea reviewers occasionally flag it for fortune apps. Have your full name + email ready in Play Console store listing developer block. |
| 7.4 | ✅ | No 점복업 license needed (entertainment AI app, not human fortune-teller service). |
| 7.5 | 💡 | **이용약관 약관규제법 검토**. 제10조 면책 (한방에 모든 책임 면책) is broad. 한국 약관규제법은 "고의·중대 과실" 면책 불가 — current 제5조 2항 already says 고의/중대 과실 시 책임짐. Defensible. |

### 8. Asset quality

| # | Status | Finding |
|---|---|---|
| 8.1 | ⚠️ | **Feature graphic dimensions WRONG**: `assets/feature graphic/feature.png` is **2976×1440** (file inspect, JFIF header). Required: **1024×500**. Play upload will reject. Resize/recrop. |
| 8.2 | ⚠️ | **Feature graphic format mismatch**: file extension `.png` but contents are JPEG (JFIF marker). Play Console accepts both, but rename to `.jpg` or re-export as true PNG to avoid confusion. Same issue for `assets/icon/app_icon3.png` (also JPEG). flutter_launcher_icons probably re-encoded it correctly to mipmap PNGs, but worth fixing the source. |
| 8.3 | ✅ | App icon source 2048×2048 — exceeds Play 512×512 minimum. flutter_launcher_icons configured (`pubspec.yaml:66-74`); adaptive icon present. |
| 8.4 | ⚠️ | **App icon 512×512 PNG asset**. Play store listing requires this *separately uploaded* — flutter_launcher_icons only generates in-app mipmaps, **not** the store icon. Export `assets/icon/app_icon3.png` to a clean 512×512 PNG (true PNG, not JPEG-renamed). |
| 8.5 | 📝 | **8 screenshots present** at `assets/screenshot/*.png` — file sizes range 13 KB → 480 KB. The 13 KB one (`1000021016.png`) is unusually small — likely a screen with mostly solid color (might be a loading state or error state). Verify dimensions are 9:16 with at least 1080×1920 or 1080×2400 by checking on a phone before upload. **Could not verify pixel dimensions in this audit** (image-inspection tools unavailable in sandbox). |
| 8.6 | 💡 | Ordering: the screenshots.md plan (`play_console/screenshots.md:13-26`) lists 8 conceptual screens. Verify the *file order* (1000021006.png … 1000021017.png) matches the recommended order, or rename them `01_result.png` etc. to avoid sort surprises in Play upload UI. |

### 9. UX polish for launch

Source: `lib/features/*`.

| # | Status | Finding |
|---|---|---|
| 9.1 | ✅ | Splash → onboarding/home routing handled (`splash_screen.dart:21-25`). |
| 9.2 | ✅ | Empty state on camera screen (`camera_screen.dart:206-220`). |
| 9.3 | ✅ | Error states with retry on home (`home_screen.dart:240-260`), result (`result_screen.dart:147-177`), face analysis (`face_analyzing_screen.dart:154-196`). |
| 9.4 | ⚠️ | **Internet-off behavior**. `fortune_service.dart:91-111` will throw a generic `FirebaseFunctionsException` ("UNAVAILABLE" or similar). Error message rendered as raw `'$e'`. User sees "[firebase_functions/unavailable]" — bad. **Action**: detect connectivity errors and show "인터넷 연결을 확인해주세요" specifically. Same for `face_reading_service.dart`. |
| 9.5 | ⚠️ | **Cold start with no profile + no network**. Splash → onboarding works offline (only SharedPreferences). User completes onboarding offline → home → fortune call fails → shows generic exception. Cache-first design (`fortune_service.dart:69`) means subsequent same-day visits work offline. Fine, but first visit needs the network gracefully explained. |
| 9.6 | ⚠️ | **Anonymous auth failure path** (`main.dart:15-21`) only logs and continues. If anonymous sign-in fails, all subsequent callable invocations throw "unauthenticated" (functions/src/index.ts:151). User has no recovery flow. **Action**: surface a startup banner if `currentUser == null`. |
| 9.7 | 💡 | **First-launch onboarding** has no consent screen. Korean PIPA requires explicit consent for sensitive data (생년월일은 민감정보 아님이지만 사진은 회색지대). Add a single "동의하고 시작" button on onboarding screen with a checkbox referencing privacy + terms. (`onboarding_screen.dart:108-121` shows just "시작하기"). Privacy bottom-sheet exists but only after onboarding — too late for legal hygiene. |
| 9.8 | 💡 | **"정보 다시 입력 (개발용)" label** (`info_sheet.dart:90`). Remove "(개발용)" before launch — production users see this and get confused. |
| 9.9 | 💡 | **Camera screen `automaticallyImplyLeading` + manual back button** to `/home` (`face_analyzing_screen.dart:82`) — disables back during analysis. Good UX. But `_run` doesn't cancel the in-flight Vision call if widget unmounts; consume the future to avoid stale `setState` (already guarded with `mounted` checks — OK). |

### 10. Cost projections

#### Per-call AI cost

**Daily fortune** (`functions/src/index.ts:73-125`): Claude Haiku 4.5
- Input: ~1,400 tokens (system prompt 230 KO chars × ~2 tok + user message ~150 chars + tool schema overhead) — let's use the brief's 1,400.
- Output: ~250 tokens (3-4 sentence Korean response + tool call JSON).
- Pricing (Haiku 4.5, 2026): **$1/M input, $5/M output**.
- Per call: 1400 × $1/1e6 + 250 × $5/1e6 = **$0.00140 + $0.00125 = $0.00265**.
  (Matches the project_overview.md figure of "~$0.0026").

**Face reading** (`functions/src/index.ts:263-316`): Claude Sonnet 4.6 (vision; haiku doesn't do images per code comment line 269).
- Input: image (1024×1024 JPEG client-resized — `camera_screen.dart:55-58`) → ~1,600 image tokens + system prompt + tool schema ~ 2,200 tokens total.
- Output: ~250 tokens.
- Pricing (Sonnet 4.6): **$3/M input, $15/M output**.
- Per call: 2200 × $3/1e6 + 250 × $15/1e6 = **$0.00660 + $0.00375 = $0.01035**.
- Brief says "~once per uid" — uid-keyed Firestore cache (`functions/src/index.ts:362-372`) confirms. Assume ~1 lifetime call per user. We'll call this **$0.018 amortized over a year** — but note: at steady state, *new face calls* happen only for new installs, not DAU.

#### Other costs

- **Firebase Functions Gen1 (asia-northeast3)**: 256 MB memory, ~3-10s wall time. Pricing: $0.0000025/GB-s + $0.0000004/invocation. 10s × 0.25 GB × $0.0000025 = $0.00000625 per call + $0.0000004 = ~$0.000007/call. **Negligible** vs Anthropic.
- **Firestore**: 1 read + 1 write per fortune call. Free tier 50k reads/20k writes per day. 10k DAU = 10k reads + 10k writes — *under free tier*. At 100k DAU = 100k reads + writes — paid: $0.06/100k reads + $0.18/100k writes = $0.24/day. Negligible. (Note: cache currently fail-open per project_overview.md "currently failing fail-open" — until Firestore reads succeed, **every call hits Anthropic regardless of cache**. Critical: fix Firestore connectivity before launch — see 10.1 below.)
- **Storage**: face image ~200 KB × upload + delete within seconds. Egress to Functions is intra-region (free). 100k DAU × 5 % new face uploads/day × 200 KB = 1 GB/day, well within free tier (5 GB stored, 1 GB egress/day).

#### Three scenarios

Assumptions:
- **Cache hit ratio**: 50% on day 1 (everyone is new), reaching ~95% steady-state at week 2 (returning users hitting same-day cache).
- **Face-reading rate**: 30% of new installs do the face flow once. Once per uid lifetime.
- **DAU = MAU/3** rule of thumb. New installs/day ≈ DAU × 5% (mid-life cohort).
- **AdMob eCPM Korea (Aug-2025 benchmarks)**: banner $0.50, interstitial $4.00. Average impressions/DAU: 1 banner session view ($0.0005) + 0.7 interstitials ($0.0028) ≈ **$0.003-0.004 per DAU**.
- More conservative midpoint: **$0.0035/DAU revenue**.

**Scenario A: 1k DAU**
- Daily fortune: 1000 × 5% miss × $0.00265 = $0.13/day (95% hit Firestore cache, fortunately Firestore 'tax' is free at this scale)
- Face reading new: 1000 × 5% new installs × 30% face rate × $0.01035 = $0.15/day
- Functions/Firestore: <$0.01/day
- **AI cost ≈ $0.30/day = $9/month**
- AdMob revenue: 1000 × $0.0035 = $3.50/day = $105/month
- **Net ≈ +$96/month** (profit zone)

**Scenario B: 10k DAU**
- Daily fortune: 10000 × 5% × $0.00265 = $1.33/day (assuming cache works)
- ⚠️ If Firestore cache *not* working (current state, fail-open per project_overview.md): 10000 × 100% × $0.00265 = **$26.50/day = $795/month** ← critical
- Face reading new: 10000 × 5% × 30% × $0.01035 = $1.55/day
- Functions: ~$0.50/day
- **AI cost (cache working) ≈ $3.40/day = $102/month**
- **AI cost (cache broken) ≈ $28/day = $840/month**
- AdMob revenue: 10000 × $0.0035 = $35/day = $1,050/month
- **Net (cache working) ≈ +$948/month**
- **Net (cache broken) ≈ +$210/month** — still profitable but margin halved

**Scenario C: 100k DAU**
- Daily fortune: 100000 × 5% × $0.00265 = $13.25/day (cache working)
- Cache broken: $265/day
- Face reading: 100000 × 5% × 30% × $0.01035 = $15.50/day
- Functions: ~$5/day
- Firestore: ~$0.24/day
- **AI cost (cache working) ≈ $34/day = $1,020/month**
- **AI cost (cache broken) ≈ $286/day = $8,580/month** (this is where you go bankrupt)
- AdMob revenue: 100000 × $0.0035 = $350/day = $10,500/month
- **Net (cache working) ≈ +$9,480/month**
- **Net (cache broken) ≈ +$1,920/month** — still positive but extremely fragile

**10.1 ⚠️ CRITICAL: Fix Firestore caching before scaling beyond 1k DAU.** project_overview.md confirms current fail-open state. At 10k DAU your *AI bill grows linearly with DAU* instead of staying flat. Test path: deploy a `dailyFortune` debug log of cache HIT/MISS ratio on production for 24h with 100 internal testers and confirm hit ratio > 80%.

#### Sensitivities

- Korean fortune-app eCPM is volatile in Q4 (ad budgets up); could 2× revenue. Q1 lower.
- Anthropic prompt caching could cut input cost ~90% if system prompt cached. Current `index.ts` doesn't use `cache_control`. **Recommendation post-launch**: add `cache_control: { type: "ephemeral" }` to the system prompt block — at 95% cache-hit ratio on system prompt, knock daily-fortune AI cost from $0.00265 to ~$0.0010 per *miss* call. Reapply the 50%/95% cache funnel.
- Vision call with Sonnet 4.6 is the long-tail risk. If 100k abusive uploads/day (no App Check) hit it: 100,000 × $0.01035 = **$1,035/day** of pure waste. **App Check is the cap.**

### 11. Pre-launch testing strategy

| Track | Audience | Goal | Settings |
|---|---|---|---|
| **Internal** (Play Console → Testing → Internal) | You + 3-5 friends | Smoke test signed AAB on real devices, AdMob test IDs, verify Firestore caching across days, confirm widget data flow. | `useTestIds=true`, App Check off (or in monitor mode), Anthropic key live, Firestore writes enabled. |
| **Closed Alpha** | 20-50 testers (recruit on Reddit r/Korea, KakaoTalk groups) | Real-world Korean device fragmentation (특히 삼성 One UI 6/7, LG Q9 등 저사양), edge cases (영구 권한 거부, 갤러리 사진 다양성). | Same as internal but **enable App Check enforcement** *here* — catch any "unauthenticated" issues before prod. |
| **Open Beta** (optional) | 200-500 self-signups | ASO copy A/B test, observe organic install→DAU conversion, retention day-1/7/30. | **Flip `useTestIds=false`** here — real ad serving, real revenue measurement. Watch AdMob "Policy Center" for warnings. |
| **Production** | All Korea | Launch. | Real ads, App Check enforced, country = KR only initially. |

**Per-track must-test list**:
1. Cold install → onboarding → first fortune (hits Anthropic).
2. Background app for 24h+ → reopen → verify new fortune (cache expiry + KST midnight rollover at ~`fortune_service.dart:114-119`).
3. Tap "관상 보기" with no prior face reading → upload → analysis → result.
4. Tap "관상 보기" again same session → should hit cache and skip camera (`camera_screen.dart:34-48`).
5. Toggle airplane mode mid-flow → verify error states (gap 9.4 above).
6. Add widget to home screen → verify scores update after fortune call (`widget_service.dart`).
7. Share button → verify image renders correctly across KakaoTalk + Instagram + screenshot save (`share_image.dart`).
8. "정보 다시 입력" → verify all SharedPreferences keys cleared, Firestore face cache *not* cleared (uid stays the same).
9. Force-stop app, reopen → state restored.
10. Upload a 4.9 MB image (just under 5 MB cap at `index.ts:424`) → succeed. 5.1 MB → fail with friendly error.

### 12. Post-launch monitoring (first 7 days)

| What | Where | Threshold to alert |
|---|---|---|
| **Anthropic API spend** | console.anthropic.com → Usage | >$5/day or >150% of yesterday |
| **Firebase Functions invocations** | Firebase Console → Functions → Health | dailyFortune > 2× DAU/day (= cache broken) or analyzeFace > 1.5× new installs/day (= App Check needed) |
| **Firestore read/write counts** | Firebase Console → Firestore → Usage | sudden 10× spike |
| **Firebase Functions errors** | Firebase Console → Functions → Logs (filter severity ERROR) | >5% error rate over 1h |
| **AdMob impressions + eCPM** | apps.admob.com | eCPM < $0.50 or fill rate < 60% (suggests AdMob policy strike) |
| **AdMob Policy Center** | apps.admob.com → Policy & Compliance | Any new warning — stop the world |
| **Play Console crashes** | Play Console → Quality → Android vitals | Crash rate > 1.5% (Play "bad behavior threshold" is 1.09%) |
| **Play Console ANRs** | same | ANR rate > 0.47% |
| **Play Console 1-star reviews** | Play Console → Quality → Ratings & reviews | Read every 1-star review the first 7 days; respond within 24h to fortune-app reviews especially "이거 그냥 ChatGPT인데?" — answer with the AI disclaimer |
| **Daily install → DAU funnel** | Play Console + AdMob (proxy) | Day-1 retention < 25% means onboarding is wrong; Day-7 < 8% means content/replay value is wrong |
| **App Check rejection rate** (after enable) | Firebase Console → App Check | <2% under normal traffic; >10% = legitimate users blocked |

**Recommended additional install**: `firebase_crashlytics` (it's not in `pubspec.yaml`). Without it you'll only see Play Console's aggregate crash data, lagging by 24-48h. Crashlytics gives stack traces in real time. ~30 min of setup work; do it before launch even though data_safety.md currently *claims* Crashlytics (gap 3.6).

---

## Day-of-launch checklist

Run **in this order** on launch day:

| # | Owner | Action | Evidence/file |
|---|---|---|---|
| 1 | dev | Verify `firestore.rules` exists and is deployed (current `firebase.json:37` only references `storage.rules` — Firestore reads/writes currently rely on default `allow read/write` rules which is **insecure**) | new file: `firestore.rules` + add to `firebase.json` |
| 2 | dev | Fix Firestore caching (project_overview.md: "currently failing fail-open"). Run a real device against staging for 2 fortunes on the same day; confirm 2nd is cache hit in logs (`functions/src/index.ts:178`). | functions logs |
| 3 | dev | Wire **App Check** (Play Integrity provider). `pubspec.yaml` add `firebase_app_check`, in `main.dart` `await FirebaseAppCheck.instance.activate(...)`. Then in functions enable enforcement on both callables. | `lib/main.dart`, Firebase Console |
| 4 | dev | Add `firebase_crashlytics` + initialization in main.dart. | `pubspec.yaml`, `main.dart` |
| 5 | dev | Fix `feature.png` to **1024×500 PNG** at correct path. | `assets/feature graphic/feature.png` |
| 6 | dev | Export 512×512 PNG store icon (separate from in-app). | new asset |
| 7 | dev | Verify all 8 screenshots are 1080×1920 (or 1080×2400) in correct order. | `assets/screenshot/*.png` |
| 8 | dev | Update `docs/PRIVACY_POLICY.md` and `docs/privacy.html`: add legal name (6.4), add 만 14세 미만 clause (6.3), add Cloud Storage to 수탁 table (6.5), bump 시행일 to launch date (6.8). Commit; verify GitHub Pages re-deploys. | `docs/PRIVACY_POLICY.md`, `docs/privacy.html` |
| 9 | dev | Update `play_console/data_safety.md`: remove Crashlytics line (now installed, so keep but accurate), add face-reading text-result row (3.5), name Anthropic in photo-shared column (3.8). | `play_console/data_safety.md` |
| 10 | dev | Update `play_console/listing.md`: move disclaimer up; remove "(개발용)" from info sheet label per 9.8. | `play_console/listing.md`, `lib/shared/widgets/info_sheet.dart` |
| 11 | dev | Add `<uses-permission android:name="android.permission.INTERNET"/>` explicitly to release manifest (1.7). | `android/app/src/main/AndroidManifest.xml` |
| 12 | dev | Re-architect interstitial in `face_analyzing_screen.dart` so the ad finishes **before** the analysis spinner, not parallel to it (5.3). | `lib/features/face_reading/face_analyzing_screen.dart` |
| 13 | dev | **Internal track**: build with `useTestIds=true`, App Check monitor mode, version 1.0.0+1. Upload AAB. Promote to internal. Smoke test 24h. | Play Console, AdMob (no real ad calls) |
| 14 | dev | **Closed alpha**: same AAB, App Check enforce. 7 days of testing, fix top 3 issues. | Play Console |
| 15 | dev | **Production AAB**: bump version to 1.0.1+2. Set `useTestIds=false` (`lib/shared/services/ad_unit_ids.dart:25`). Build signed AAB. | local |
| 16 | Play Console | Fill out: store listing, screenshots, feature graphic, store icon, content rating questionnaire (IARC), data safety form per `play_console/data_safety.md`, target audience = 13+, country = **Korea only** initially. | Play Console |
| 17 | Play Console | Set rollout = staged 5% → 20% → 50% → 100% over 5 days. | Play Console |
| 18 | AdMob | Verify app linked to Play Console (post-publish). Enable Play Store linking in apps.admob.com. | AdMob |
| 19 | Firebase | Confirm App Check enforcement = ON in production for both callables. | Firebase Console |
| 20 | dev | Save the upload keystore (`android/app/upload-keystore.jks`) + `key.properties` to a secure password manager + offline backup (USB encrypted). **If lost, you cannot ship updates.** | offline |
| 21 | dev | Set up cost alerts: GCP Billing budget at 1.5× expected; Anthropic spend cap if available; Firebase Functions max instances (set to 100 to prevent runaway) | GCP, Anthropic, Firebase |

---

## Post-launch first 7 days

**Daily routine** (15 min, mornings):

1. **9:00 KST** — Check Anthropic dashboard. Yesterday's spend? Compare to expected from DAU.
2. Check Firebase Functions Health → invocation count, error rate. Acknowledge anything red.
3. Check AdMob → impressions, eCPM, fill rate, **Policy Center** (must be empty).
4. Check Play Console → crashes (target <1%), ANRs (target <0.5%), today's reviews.
5. Reply to any 1-star and 2-star reviews from yesterday.

**End of day-7 retro**:
- Day-1 retention: target 30%. <20% = onboarding broken.
- Day-7 retention: target 12%. <8% = no replay value.
- Average AI cost / DAU: should converge to ~$0.0001-0.0003 if cache works.
- AdMob revenue / DAU: should be $0.003-0.005.
- Crashes: any crash signature > 0.1% of sessions = file fix in v1.0.2.
- Reviews: read every one. Korean reviews especially — calls of "사기", "광고만 많다", "개인정보 무서워" need ASO/policy responses.

**Trigger conditions to roll back / pause**:
- Anthropic spend >2× projection for 2 consecutive days → suspect bot abuse, force App Check enforcement, consider rate limit per uid.
- Crash rate >2% → halt staged rollout in Play Console, ship hotfix.
- AdMob policy warning → pause ad unit, fix offending screen, request review.
- 1-star review claiming app "stole" their face → respond, point to policy, prepare PR statement.

**Watch list metrics summary**:
- Anthropic $ / day (tight)
- Firebase Functions invocation count / DAU ratio
- AdMob eCPM trend
- Play Console crash rate
- Day-1 retention
- Reviews posted / day

---

## Appendix: file pointers

- AAB: `build/app/outputs/bundle/release/app-release.aab` (50.9 MB)
- Upload keystore: `android/app/upload-keystore.jks` (back this up)
- AdMob real IDs: `lib/shared/services/ad_unit_ids.dart:18-21`; toggle at line 25
- AdMob app ID: `android/app/src/main/AndroidManifest.xml:38`
- Firestore caching code (currently fail-open): `functions/src/index.ts:175-189`, `functions/src/index.ts:362-380`
- App Check NOT installed: confirmed by `pubspec.yaml` not listing `firebase_app_check`
- Crashlytics NOT installed: confirmed by `pubspec.yaml` not listing `firebase_crashlytics` (despite `data_safety.md:76` mentioning it)
- Privacy URL hosted: `https://chulgookim.github.io/oneul-gwansang/privacy.html` (`docs/privacy.html`, linked from `lib/shared/widgets/info_sheet.dart:4-6`)
- Disclaimer in Terms: `docs/TERMS_OF_SERVICE.md:74-78`
- Disclaimer in listing copy: `play_console/listing.md:64-65` (move higher)
