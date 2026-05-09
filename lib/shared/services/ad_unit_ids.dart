/// AdMob 광고 단위 ID. 출시 전 반드시 실제 ID로 교체할 것.
///
/// 실제 ID 발급:
/// 1. https://apps.admob.com → Apps → "ADD APP"
/// 2. Android, applicationId `com.kcgkyg.fortune_app` 입력
/// 3. Ad Units 섹션에서 "ADD AD UNIT" → Banner / Interstitial 각각 생성
/// 4. 발급된 ID로 [_realBanner], [_realInterstitial] 채우고 [useTestIds]를 false로
///
/// 테스트 ID는 Google이 제공하는 공식 안전 ID. 실제 광고 안 뜨고 더미만 표시됨.
class AdUnitIds {
  // ── 테스트 ID (개발 중 무한 사용 가능, 실제 광고 노출 X)
  static const String _testBanner =
      'ca-app-pub-3940256099942544/6300978111';
  static const String _testInterstitial =
      'ca-app-pub-3940256099942544/1033173712';

  // ── 프로덕션 ID (TODO: AdMob 콘솔에서 발급 받아 채울 것)
  static const String _realBanner = '';
  static const String _realInterstitial = '';

  /// 출시 시 false로 변경. true 상태로 출시하면 수익 0원.
  static const bool useTestIds = true;

  static String get banner => useTestIds ? _testBanner : _realBanner;
  static String get interstitial =>
      useTestIds ? _testInterstitial : _realInterstitial;
}
