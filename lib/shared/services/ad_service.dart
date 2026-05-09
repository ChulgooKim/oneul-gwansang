import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_unit_ids.dart';

/// AdMob 광고 로딩·표시 래퍼.
///
/// 사용 패턴:
/// - 배너: [createBanner]로 인스턴스 받고 [AdWidget]에 넣기. 위젯 dispose 시 ad.dispose() 호출
/// - 전면: 화면 진입 시 [preloadInterstitial], 결과 표시 직전 [showInterstitial] 호출
///
/// 광고가 안 떠도 앱 흐름은 멈추지 않도록 모든 콜백이 fail-safe.
class AdService {
  InterstitialAd? _interstitial;
  bool _interstitialLoading = false;

  /// 전면광고가 즉시 노출 가능한 상태인지. 거짓 안내멘트 방지용.
  bool get isInterstitialReady => _interstitial != null;

  /// 미리 로드해두면 [showInterstitial] 호출 시 즉시 노출 가능.
  /// 앱 시작 또는 결과 화면 진입 직전에 호출 권장.
  Future<void> preloadInterstitial() async {
    if (_interstitial != null || _interstitialLoading) return;
    _interstitialLoading = true;

    await InterstitialAd.load(
      adUnitId: AdUnitIds.interstitial,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          debugPrint('[ad] interstitial loaded');
          _interstitial = ad;
          _interstitialLoading = false;
        },
        onAdFailedToLoad: (error) {
          debugPrint('[ad] interstitial failed to load: $error');
          _interstitial = null;
          _interstitialLoading = false;
        },
      ),
    );
  }

  /// 미리 로드된 전면 광고를 표시. 광고 닫히거나 로드 실패 시 [onComplete] 호출.
  /// 광고 표시 여부와 관계없이 [onComplete]는 반드시 한 번 호출됨.
  Future<void> showInterstitial({required VoidCallback onComplete}) async {
    final ad = _interstitial;
    if (ad == null) {
      debugPrint('[ad] interstitial not ready '
          '(loading=$_interstitialLoading) — skipping');
      // 다음 시도를 위해 다시 로드 시작
      preloadInterstitial();
      onComplete();
      return;
    }
    debugPrint('[ad] showing interstitial');
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (ad) {
        ad.dispose();
        _interstitial = null;
        onComplete();
      },
      onAdFailedToShowFullScreenContent: (ad, error) {
        debugPrint('[ad] interstitial show failed: $error');
        ad.dispose();
        _interstitial = null;
        onComplete();
      },
    );
    _interstitial = null;
    await ad.show();
    // 다음 노출을 위해 백그라운드로 새로 로드
    preloadInterstitial();
  }

  /// 배너 광고 인스턴스 생성. 호출자가 [BannerAd.load] → [AdWidget]에 사용 → dispose 책임.
  BannerAd createBanner({
    AdSize size = AdSize.banner,
    void Function(Ad)? onAdLoaded,
    void Function(Ad, LoadAdError)? onAdFailedToLoad,
  }) {
    return BannerAd(
      adUnitId: AdUnitIds.banner,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: onAdLoaded,
        onAdFailedToLoad: (ad, error) {
          debugPrint('[ad] banner failed: $error');
          ad.dispose();
          onAdFailedToLoad?.call(ad, error);
        },
      ),
    );
  }
}

final adServiceProvider = Provider((_) => AdService());
