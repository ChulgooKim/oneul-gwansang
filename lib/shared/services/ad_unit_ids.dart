import 'package:flutter/foundation.dart';

/// AdMob 광고 단위 ID.
///
/// **빌드 모드에 따라 자동 전환** — `kDebugMode`로 컴파일 타임에 결정되므로
/// 사람이 플래그를 깜빡 못 뒤집어서 발생하는 사고를 원천 차단:
/// - `flutter run` (debug) → 항상 테스트 ID
/// - `flutter build apk/appbundle --release` → 항상 실제 ID
///
/// 실제 ID는 https://apps.admob.com → Apps에서 발급 (2026-05-10 등록).
/// 테스트 ID는 Google이 제공하는 공식 안전 ID — 실제 광고 안 뜨고 더미만 표시.
class AdUnitIds {
  // ── 테스트 ID (debug 빌드에서만 사용)
  static const String _testBanner =
      'ca-app-pub-3940256099942544/6300978111';
  static const String _testInterstitial =
      'ca-app-pub-3940256099942544/1033173712';

  // ── 프로덕션 ID (release 빌드에서만 사용)
  static const String _realBanner =
      'ca-app-pub-6803274578103536/6399207215';
  static const String _realInterstitial =
      'ca-app-pub-6803274578103536/2428172611';

  static String get banner => kDebugMode ? _testBanner : _realBanner;
  static String get interstitial =>
      kDebugMode ? _testInterstitial : _realInterstitial;
}
