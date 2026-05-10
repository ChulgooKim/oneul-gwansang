# Code Quality Audit — 오늘의 관상

Date: 2026-05-10
Reviewer: code-quality audit pass (pre-beta)
Files reviewed: all of `lib/**` (16 dart files), `functions/src/index.ts`, `test/widget_test.dart`, `pubspec.yaml`, `analysis_options.yaml`. `play_console/` and `docs/` excluded per scope.

## Summary
- Critical: 4
- Recommended: 9
- Optional: 6

The codebase is small and clean overall — `flutter analyze` is silent and naming/structure is consistent. The most important issues cluster around **state-reset correctness** (face cache survives profile reset), **a refresh button that does nothing useful** (cache always wins), and a **pre-launch flag that ships test ads**.

## Findings

### Critical (will cause bugs or block launch)

#### 1. Home "운세 다시 받기" refresh button silently no-ops
- File: `lib/features/home/home_screen.dart:81`, `lib/shared/services/fortune_service.dart:66-80`
- Issue: `IconButton` calls `ref.invalidate(dailyFortuneProvider)`. The provider re-runs `generateDailyFortune`, which **first reads the local SharedPreferences cache** for the same KST date and returns the cached result. So the user-facing "다시 받기" button visibly does nothing on its primary path. The `FortuneService.refreshDailyFortune` method (which bypasses cache) exists but is never wired up.
- Why it matters: The tooltip is "운세 다시 받기" — explicit user contract. Today it's a placebo. Also error-state retry on `home_screen.dart:138`, `result_screen.dart:51`, `face_result_screen.dart:64` use the same invalidation; if the previous failure was due to a transient server error AFTER cache miss, retry is fine — but for any "force refresh" intent, this is broken. Beta users will report it as a bug.
- Suggested fix: Either (a) remove the refresh icon for v1 (simplest), or (b) introduce a `forceRefreshFortuneProvider` / parameterized provider that calls `refreshDailyFortune`. Note: also need to consider server-side cache (`functions/src/index.ts:177` returns Firestore cache regardless), so a true "force" needs a `force: true` flag through the callable.
- Effort: S (remove) / M (proper force-refresh path through callable + functions)

#### 2. Profile reset leaves face-reading cache + in-memory state stale
- File: `lib/features/home/home_screen.dart:63-68`, `lib/shared/services/user_profile_service.dart:27-30`, `lib/features/face_reading/face_reading_service.dart:113-128`
- Issue: `_resetProfile` clears `user_profile` from SharedPreferences and invalidates `userProfileProvider`/`dailyFortuneProvider`, but it does NOT:
  1. Remove the `face_reading_cache_v1_<uid>` SharedPreferences key, so the next user keeps the previous user's 관상.
  2. Clear `faceReadingResultProvider` in-memory state (`FaceReadingController.clear()` exists but is never called).
  3. Invalidate `resolvedFaceReadingProvider`.
  4. Clear the `daily_fortune_cache_v1` SharedPreferences entry — the invalidate just re-reads the cached fortune for the same date.
- Why it matters: This is the only "reset" path users have (info_sheet → "정보 다시 입력"). After re-onboarding with a different birthday/gender, they'll see results computed for the old profile until tomorrow (fortune) and forever (face). It's framed as 개발용 today but it ships in the info sheet for beta users.
- Suggested fix: In `_resetProfile`, also call `FaceReadingService.clearLocalCache(uid)`, `ref.read(faceReadingResultProvider.notifier).clear()`, `prefs.remove('daily_fortune_cache_v1')`, and invalidate the face providers. Add a `clear()` method on `FortuneService` and `FaceReadingService` to encapsulate.
- Effort: S

#### 3. AdMob `useTestIds = true` will ship to Play Store unless flipped manually
- File: `lib/shared/services/ad_unit_ids.dart:25`
- Issue: A single `const bool useTestIds = true` gates all ad IDs. There is no build-time guard, no `kReleaseMode` check, no CI assertion. The comment says "Play Store 정식 출시 직전에만 false로 전환" — relying on humans to flip a const before a release build is exactly the failure mode that produces zero-revenue launches.
- Why it matters: The whole monetization model is AdMob. Shipping with test IDs = $0 revenue and confused user reviews about identical "Test Ad" text. Also: the inverse risk (clicking real ads in dev) is even worse (account ban) — so a `kDebugMode ? testId : realId` flip is preferable.
- Suggested fix: Replace with `static bool get useTestIds => kDebugMode;` (import `package:flutter/foundation.dart`) so debug builds always use test IDs and release builds always use real ones. If beta needs test IDs in release builds for now, gate by `String.fromEnvironment('AD_ENV')` and pass via `--dart-define=AD_ENV=test`.
- Effort: XS

#### 4. `analysisFuture` exception swallowed if widget unmounts during ad
- File: `lib/features/face_reading/face_analyzing_screen.dart:39-66`
- Issue: The flow is documented as a "noop-listener trick" — `analysisFuture.then<void>((_) {}, onError: (_) {})` attaches a listener to silence "unhandled future error" while the ad runs. Then the real `await analysisFuture` re-catches the error to set `_error`. But if the user kills the activity (or `mounted` flips to false) between `await ads.showInterstitial(...)` and `await analysisFuture`, the catch branch sees the error, but the early `if (!mounted) return;` is only inside the announcing path. The catch block does check `if (!mounted) return;` — so the error is silently dropped (no logging, no telemetry). Combined with `debugPrint`-only error reporting in `face_reading_service.dart:101`, post-mortem on field failures will be blind.
- Why it matters: The Vision call is expensive (~$0.01+) and user-impacting. A silent unmount-during-error scenario means we charged the user time, paid Anthropic, and have no record of what went wrong.
- Suggested fix: At minimum, log via `debugPrint` (or a real reporter) inside the catch BEFORE the mounted check. Better: use a `ProviderListener`-backed `AsyncNotifier` so error reporting is centralized in the controller, not in the widget's `_run` method.
- Effort: S

### Recommended

#### 5. Duplicate `_ErrorBody` widget in 3 screens
- File: `lib/features/home/home_screen.dart:240`, `lib/features/result/result_screen.dart:147`, `lib/features/face_reading/face_analyzing_screen.dart:154`
- Issue: Each screen has its own private `_ErrorBody` (icon + headline + message + retry button). Same shape, slightly different styling. Same goes for `_LoadingCard`/`_LoadingBody` (3 variants). `face_result_screen.dart:196` has `_ErrorCard` that's a fourth variant.
- Suggested fix: Extract `lib/shared/widgets/result_state_views.dart` exporting `ResultErrorView`, `ResultLoadingView`. Standardize the message, icon, and Korean copy. Saves ~120 lines and makes future copy tweaks one-touch.
- Effort: S

#### 6. `ResultScreen` accepts `faceReading` constructor arg + `extra` that nothing passes
- File: `lib/features/result/result_screen.dart:18-27`, `lib/core/router/app_router.dart:39`
- Issue: The screen has `final FaceReading? faceReading;` and reads `GoRouterState.of(context).extra` for a `FaceReading`, but the only callers (`home_screen.dart:50,55`) do `context.go('/result')` with no extra. The face reading flow uses the dedicated `/face-result` → `FaceResultScreen`. `ResultScreen` is exclusively the daily-fortune-only screen.
- Suggested fix: Delete the `faceReading` parameter and the `extra is FaceReading ? extra : null` branch from `ResultScreen`. Remove the `FaceReading` import, simplify the AppBar title to a constant `'오늘의 운세'`, and drop `faceReading` from the `_ResultBody` param + `FortuneCard` call. Dead branch + dead import.
- Effort: XS

#### 7. `cachedFaceReadingProvider` is dead code
- File: `lib/features/face_reading/face_reading_service.dart:152-154`
- Issue: Defined but never `ref.watch`/`ref.read` anywhere. `resolvedFaceReadingProvider` (in `face_reading_controller.dart:24`) replaced it but the original was left behind.
- Suggested fix: Delete it.
- Effort: XS

#### 8. `WidgetService` instantiated fresh on every fortune fetch; `widgetServiceProvider` exists but unused
- File: `lib/shared/services/fortune_service.dart:72,78,87`, `lib/shared/services/widget_service.dart:62`
- Issue: `FortuneService.generateDailyFortune` and `refreshDailyFortune` call `WidgetService().updateFortune(...)` — `new` allocation each time. Meanwhile `widgetServiceProvider` is exported at line 62 of `widget_service.dart` and never used. Inconsistent with the rest of the codebase, where every other service is provider-injected.
- Suggested fix: Either inject `WidgetService` into `FortuneService` (constructor) and provide both via Riverpod, or remove the unused provider for honesty. Provider-based is consistent with `userProfileServiceProvider`, `adServiceProvider`, etc.
- Effort: XS

#### 9. `FortuneShareService` `new`-allocated at button-press time
- File: `lib/features/result/result_screen.dart:89`, `lib/features/face_reading/face_result_screen.dart:116`
- Issue: Both call sites do `await FortuneShareService().shareFortuneCard(...)` — same anti-pattern as #8. No provider, just `new` at use.
- Suggested fix: Add `final fortuneShareServiceProvider = Provider((_) => FortuneShareService());` and `ref.read` at call sites.
- Effort: XS

#### 10. `_ResultBody`/`_ShareSection` duplicate share-state machinery
- File: `lib/features/result/result_screen.dart:67-145`, `lib/features/face_reading/face_result_screen.dart:91-141`
- Issue: Both screens have a private `StatefulWidget` with `bool _sharing`, identical `_onShare` (try/catch, SnackBar, finally setState). Different surrounding plumbing (face_result waits for face+fortune AsyncValues) but the share button + busy-state logic is copy-pasted.
- Suggested fix: Extract `class FortuneShareController` (a `StateNotifier<bool>` or local `ValueNotifier<bool>`) and a `ShareSectionScaffold` widget that takes `({required VoidCallback? onShare, required bool ready})`. Both screens become 5 lines.
- Effort: S

#### 11. Manual render pipeline in `share_image.dart` leaks render objects
- File: `lib/shared/widgets/share_image.dart:96-144`
- Issue: `_renderWidgetToPng` allocates `RenderView`, `PipelineOwner`, `BuildOwner`, `RootElement` and never tears them down after capture. `image.dispose()` covers the GPU image but the render tree stays attached to the build owner. Repeated shares (or fast retries) accumulate.
- Why it matters: Most users will share once per day — small leak. But the offscreen pipeline is the kind of thing that surprises you in profiling later. Also: `platformDispatcher.views.first` can crash on backgrounded/disconnected views — fine for foreground share but worth a guard.
- Suggested fix: Wrap the pipeline in a try/finally that calls `rootElement.deactivate()`/`rootElement.unmount()` and `renderView.dispose()`. Or use the simpler approach: place a `RepaintBoundary` in the actual widget tree (offscreen via `Offstage`) and capture it via a `GlobalKey`. The manual pipeline is an optimization that may not be needed for share frequency.
- Effort: M

#### 12. 5MB face image guard runs AFTER full download
- File: `functions/src/index.ts:407-430`
- Issue: The function downloads the entire image via `file.download()` then checks `buffer.length > 5 * 1024 * 1024`. If a malicious or buggy client uploads 100MB, the function still pulls all 100MB into memory before rejecting. Storage rules don't appear to enforce size at upload (out of scope for this audit, but the function-side check is the only line of defense visible).
- Suggested fix: Call `file.getMetadata()` first (`metadata.size`), reject early, then download only if under 5MB. Same code complexity, much less wasted work.
- Effort: XS

#### 13. Local variable `data` shadows function parameter `data`
- File: `functions/src/index.ts:344-409`
- Issue: The callable's request param is `data: AnalyzeFaceRequest` (line 345). Inside, line 409 does `const [data] = await file.download();` which shadows the outer `data`. Compiler-safe, reader-hostile. The inner `data` is `Buffer`; the outer is `AnalyzeFaceRequest` and is no longer referenced after `storagePath` destructure — so it's harmless TODAY. But one new line that touches `data.gender` years from now silently uses the buffer.
- Suggested fix: `const [bytes] = await file.download(); buffer = bytes;`
- Effort: XS

### Optional

#### 14. `FortuneService.refreshDailyFortune` is dead code
- File: `lib/shared/services/fortune_service.dart:83-89`
- Issue: Never called anywhere. Drag-along from earlier design.
- Suggested fix: Delete OR wire it up as part of fix #1.
- Effort: XS

#### 15. Three KST date helpers, three implementations
- File: `lib/shared/services/fortune_service.dart:114-119` (`_todayInKorea`), `lib/shared/services/ad_service.dart:37-42` (`_adKeyForToday`), `lib/shared/utils/score_copy.dart:21-24` (`todayLabelKR`), plus `functions/src/index.ts:47-54` (server-side, fine)
- Issue: Three private/instance methods compute today-in-KST in slightly different ways. `score_copy.todayLabelKR()` actually uses `DateTime.now()` (device local time) instead of KST — a minor bug if the user is traveling abroad: the share image footer date will not match the cache key. Also a new util function would be one obvious place for future tests.
- Suggested fix: Add `String todayKstYmd()` and `String todayKstLabel()` to `lib/shared/utils/date.dart`, share across services. Use them everywhere.
- Effort: S

#### 16. Magic colors duplicated across files
- File: `lib/features/home/home_screen.dart:155,188,189,209,210`, `lib/shared/widgets/share_button.dart:20,24,46,51,56`, `lib/shared/widgets/fortune_card.dart:23-28`
- Issue: `_gold = 0xFFD4AF37`, `_purple = 0xFF6B46C1`, `_ink = 0xFF0F0B1A`, `_surface = 0xFF1A1424` are private constants in `fortune_card.dart` AND inlined as raw `Color(0xFF...)` in three other files. `app_theme.dart` defines `_gold` and `_purple` privately too — same hex.
- Suggested fix: Promote to public `AppColors` in `lib/core/theme/app_theme.dart` (or `app_colors.dart`). Reference everywhere. Saves ~6 inline color literals.
- Effort: XS

#### 17. AppBar PopScope duplication on result screens
- File: `lib/features/result/result_screen.dart:33-38`, `lib/features/face_reading/face_result_screen.dart:27-32`
- Issue: Both screens use the same `PopScope(canPop: false, onPopInvokedWithResult: (didPop, _) { if (didPop) return; context.go('/home'); })` block, plus an identical AppBar leading IconButton that goes home. Same pattern, repeated.
- Suggested fix: Either shared widget `HomeBackScaffold`, or use go_router's parent-route pattern (a shell that owns the back-to-home behavior). Low value if only 2 screens; moderate if more results screens are added.
- Effort: S

#### 18. `_HomeCard` "자세히 보기" CTA is decorative-only
- File: `lib/shared/widgets/fortune_card.dart:126-141`
- Issue: The arrow + label suggest tappable affordance but the actual tap target is `_TappableCard` in `home_screen.dart:172` wrapping the whole `FortuneCard`. The icon+text inside the card don't get their own ripple/handler. Works visually, fine for users, but a code reader will look for the missing `onTap`.
- Suggested fix: A short comment on `_HomeCard.build` clarifying that the entire card is tappable via parent `Stack`. Or move the chevron OUT of the card and into `_HomeBody` to make the affordance explicit.
- Effort: XS

#### 19. `flutter_lints: ^5.0.0` — basic preset only
- File: `analysis_options.yaml:10-11`, `pubspec.yaml:61`
- Issue: Project uses default flutter_lints with no overrides. For a beta-bound app, `prefer_const_constructors`, `avoid_print`, `unawaited_futures`, `use_build_context_synchronously` (already on by default) are nice. `unawaited_futures` would have caught the explicit `unawaited(...)` you wrote in `face_analyzing_screen.dart:31`.
- Suggested fix: Consider `very_good_analysis` or add a small custom rule set. Optional — default lints are clean.
- Effort: XS

## Untested code paths (prioritized)

The single test file is a 1+1=2 placeholder. Five highest-value tests for a beta:

1. **`FortuneService` cache hit/miss + KST boundary** (`lib/shared/services/fortune_service.dart`)
   - Why: Cache is "비용 통제 핵심" per project notes. A bug that lets the cache miss every call burns Claude tokens. Testable cheaply with fake `SharedPreferences` and a `FirebaseFunctions` mock or wrapper. Unit tests for `_todayInKorea` boundary at 14:59 UTC vs 15:00 UTC (KST midnight).

2. **`UserProfile` JSON round-trip incl. nullable `birthTime` + edge cases** (`lib/shared/models/user_profile.dart`)
   - Why: `fromJson` does `int.parse(parts[0])` with no try/catch. A corrupted `'birthTime': '12'` (no colon) crashes. `Gender.values.byName('?')` throws on bad data. A pure-dart unit test catches this in seconds.

3. **`FortuneScores.fromJson` accepting `int` vs `double`** (`lib/shared/services/fortune_service.dart:26`)
   - Why: Server returns integers, but `(json['wealth'] as num).toInt()` is defensive. If Anthropic ever returns `93.0`, the current code handles it. Test that. Also: cover negative or >100 values (clamp logic lives in widgets, not the model — so model accepts any value silently).

4. **`FaceReadingService.fetchCached` precedence + corrupt local cache** (`lib/features/face_reading/face_reading_service.dart`)
   - Why: The local→firestore→null fallback order is load-bearing for cost control + UX. Test: corrupt JSON in local cache returns null (covered by `try/catch (_)` at line 120 — but no test verifies it). Test: Firestore doc missing `category` returns null (line 56 guard). Test: writes mirror Firestore reads.

5. **Router redirects with go_router + Riverpod** (`lib/core/router/app_router.dart` + `splash_screen.dart`)
   - Why: Zero tests cover the splash → onboarding/home decision. A widget test that pumps with no profile → expects `/onboarding`, then with profile → expects `/home` is straightforward and protects the most fragile UX decision.

Honorable mentions (lower priority):

6. `AdService.hasShownResultAdToday` + KST boundary (testable, but low risk if wrong — at worst user sees 1 extra ad).
7. `score_copy.dart` thresholds (pure functions, trivial to assert each band).
8. `share_image.dart` `captureFortuneCardPng` returns non-empty PNG bytes (golden test — useful but slow).
9. `home_screen.dart` `_openResultWithAd` decision tree (already-shown vs not-ready vs show) — needs widget test infrastructure.
10. Cloud Functions `dailyFortune` cache-read-fail-then-Claude-call path — requires Firestore emulator + Anthropic mocking; high setup cost, high value.
