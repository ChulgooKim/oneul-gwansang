import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../../shared/models/user_profile.dart';
import '../../shared/services/ad_service.dart';
import '../../shared/services/fortune_service.dart';
import '../../shared/services/user_profile_service.dart';
import '../../shared/widgets/fortune_card.dart';
import '../../shared/widgets/info_sheet.dart';
import '../face_reading/face_reading_controller.dart';
import '../face_reading/face_reading_service.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  BannerAd? _banner;
  bool _bannerLoaded = false;

  @override
  void initState() {
    super.initState();
    final ads = ref.read(adServiceProvider);
    _banner = ads.createBanner(
      onAdLoaded: (_) {
        if (mounted) setState(() => _bannerLoaded = true);
      },
    );
    _banner?.load();
    // 결과 화면 진입 시점을 위해 미리 로드.
    ads.preloadInterstitial();
  }

  @override
  void dispose() {
    _banner?.dispose();
    super.dispose();
  }

  Future<void> _openResultWithAd() async {
    final ads = ref.read(adServiceProvider);
    final shownToday = await ads.hasShownResultAdToday();

    // 이미 광고를 본 날이거나 아직 광고 미준비면 바로 결과로.
    if (shownToday || !ads.isInterstitialReady) {
      if (mounted) context.go('/result');
      return;
    }

    await ads.showInterstitial(
      onComplete: () {
        if (mounted) context.go('/result');
      },
    );
    // showInterstitial은 ad.show() 직후 반환 → 이 시점에 노출 시작됨.
    await ads.markResultAdShownToday();
  }

  Future<void> _refreshFortune() async {
    final profile = ref.read(userProfileProvider).asData?.value;
    if (profile == null) return;
    try {
      // 캐시 비우고 Claude 새로 호출 — 실패하면 기존 캐시 유지됨.
      await ref.read(fortuneServiceProvider).refreshDailyFortune(profile);
    } catch (_) {
      // 에러는 invalidate 후 provider 재평가에서 ErrorBody로 노출됨.
    }
    if (!mounted) return;
    ref.invalidate(dailyFortuneProvider);
  }

  Future<void> _resetProfile() async {
    // 프로필 + 운세·관상 캐시 + 메모리 상태 모두 정리.
    // 그러지 않으면 새 프로필로 재진입했을 때 이전 사용자의 관상이 보임.
    await ref.read(userProfileServiceProvider).clear();
    await ref.read(fortuneServiceProvider).clearLocalCache();
    await ref.read(faceReadingServiceProvider).clearLocalCache();
    ref.read(faceReadingResultProvider.notifier).clear();
    ref.invalidate(userProfileProvider);
    ref.invalidate(dailyFortuneProvider);
    ref.invalidate(resolvedFaceReadingProvider);
    if (mounted) context.go('/onboarding');
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(userProfileProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('오늘의 운세'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '운세 다시 받기',
            onPressed: _refreshFortune,
          ),
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: '정보·약관',
            onPressed: () =>
                showInfoSheet(context, onResetProfile: _resetProfile),
          ),
        ],
      ),
      bottomNavigationBar: _bannerLoaded && _banner != null
          ? SafeArea(
              child: SizedBox(
                width: _banner!.size.width.toDouble(),
                height: _banner!.size.height.toDouble(),
                child: AdWidget(ad: _banner!),
              ),
            )
          : null,
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('프로필 에러: $e')),
        data: (profile) {
          if (profile == null) {
            return const Center(child: Text('프로필이 없습니다'));
          }
          return _HomeBody(
            profile: profile,
            onCardTap: _openResultWithAd,
          );
        },
      ),
    );
  }
}

class _HomeBody extends ConsumerWidget {
  final UserProfile profile;
  final VoidCallback onCardTap;
  const _HomeBody({required this.profile, required this.onCardTap});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fortuneAsync = ref.watch(dailyFortuneProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          fortuneAsync.when(
            skipLoadingOnReload: false,
            skipLoadingOnRefresh: false,
            loading: () => const _PlaceholderShell(child: _LoadingBody()),
            error: (e, _) => _PlaceholderShell(
              child: _ErrorBody(
                message: '$e',
                onRetry: () => ref.invalidate(dailyFortuneProvider),
              ),
            ),
            data: (f) => _TappableCard(
              onTap: onCardTap,
              child: FortuneCard(
                fortune: f,
                profile: profile,
                variant: FortuneCardVariant.home,
              ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => context.go('/camera'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: const Color(0xFF6B46C1),
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.face_retouching_natural),
            label: const Text(
              '관상 보기',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          // 정보 다시 입력은 AppBar 정보 아이콘 → 시트로 이동.
        ],
      ),
    );
  }
}

/// 카드를 탭하면 결과 화면으로 이동. 시각적으로는 카드 그대로지만 잉크 효과를 위에 얹는다.
class _TappableCard extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  const _TappableCard({required this.child, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onTap,
              splashColor: const Color(0xFFD4AF37).withValues(alpha: 0.15),
              highlightColor: const Color(0xFFD4AF37).withValues(alpha: 0.05),
            ),
          ),
        ),
      ],
    );
  }
}

class _PlaceholderShell extends StatelessWidget {
  final Widget child;
  const _PlaceholderShell({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1424),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFD4AF37).withValues(alpha: 0.18),
        ),
      ),
      child: child,
    );
  }
}

class _LoadingBody extends StatelessWidget {
  const _LoadingBody();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 180,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('오늘의 운세를 보고 있어요...',
                style: TextStyle(color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}

class _ErrorBody extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorBody({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('운세를 불러오지 못했어요',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Text(message,
            style: const TextStyle(color: Colors.white60, fontSize: 12)),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: const Text('다시 시도')),
      ],
    );
  }
}
