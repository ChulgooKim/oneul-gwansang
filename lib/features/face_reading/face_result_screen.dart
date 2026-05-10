import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/models/face_reading.dart';
import '../../shared/models/user_profile.dart';
import '../../shared/services/fortune_service.dart';
import '../../shared/services/user_profile_service.dart';
import '../../shared/widgets/fortune_card.dart';
import '../../shared/widgets/share_button.dart';
import '../../shared/widgets/share_image.dart';
import 'face_reading_controller.dart';

/// 관상 + 일일 운세 통합 결과 화면.
///
/// FortuneCard에 `faceReading`와 `fortune`을 함께 넣어 표시한다.
/// 하단에 공유 버튼이 떠있어 결과 카드를 1:1 PNG로 캡처해 외부 공유 가능.
class FaceResultScreen extends ConsumerWidget {
  const FaceResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final faceAsync = ref.watch(resolvedFaceReadingProvider);
    final fortuneAsync = ref.watch(dailyFortuneProvider);
    final profileAsync = ref.watch(userProfileProvider);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        context.go('/home');
      },
      child: Scaffold(
      appBar: AppBar(
        title: const Text('관상 결과'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/home'),
        ),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
              child: faceAsync.when(
                loading: () =>
                    const _LoadingCard(label: '관상 결과 불러오는 중...'),
                error: (e, _) => _ErrorCard(
                  message: '$e',
                  onRetry: () => ref.invalidate(resolvedFaceReadingProvider),
                ),
                data: (face) {
                  if (face == null) {
                    return _MissingCard(
                      onAction: () => context.go('/camera'),
                    );
                  }
                  return _ReadingBlock(
                    face: face,
                    fortuneAsync: fortuneAsync,
                    profileAsync: profileAsync,
                    onRetryFortune: () =>
                        ref.invalidate(dailyFortuneProvider),
                  );
                },
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: SafeArea(
                top: false,
                child: _ShareSection(
                  faceAsync: faceAsync,
                  fortuneAsync: fortuneAsync,
                  profileAsync: profileAsync,
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

/// 관상 + 운세 둘 다 데이터가 준비된 상태에서만 공유 버튼 활성화.
class _ShareSection extends StatefulWidget {
  final AsyncValue<FaceReading?> faceAsync;
  final AsyncValue<DailyFortune> fortuneAsync;
  final AsyncValue<UserProfile?> profileAsync;
  const _ShareSection({
    required this.faceAsync,
    required this.fortuneAsync,
    required this.profileAsync,
  });

  @override
  State<_ShareSection> createState() => _ShareSectionState();
}

class _ShareSectionState extends State<_ShareSection> {
  bool _sharing = false;

  Future<void> _onShare() async {
    final face = widget.faceAsync.asData?.value;
    final fortune = widget.fortuneAsync.asData?.value;
    final profile = widget.profileAsync.asData?.value;
    if (face == null || fortune == null || _sharing) return;

    setState(() => _sharing = true);
    try {
      await FortuneShareService().shareFortuneCard(
        fortune: fortune,
        faceReading: face,
        profile: profile,
        hideDailyFortune: true,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('공유에 실패했어요: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = widget.faceAsync.asData?.value != null &&
        widget.fortuneAsync.asData?.value != null;
    return FortuneShareButton(
      onPressed: !ready || _sharing ? null : _onShare,
      busy: _sharing,
    );
  }
}

class _ReadingBlock extends ConsumerWidget {
  final FaceReading face;
  final AsyncValue<DailyFortune> fortuneAsync;
  final AsyncValue<UserProfile?> profileAsync;
  final VoidCallback onRetryFortune;
  const _ReadingBlock({
    required this.face,
    required this.fortuneAsync,
    required this.profileAsync,
    required this.onRetryFortune,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return fortuneAsync.when(
      loading: () => const _LoadingCard(label: '오늘의 운세를 보고 있어요...'),
      error: (e, _) => _ErrorCard(
        message: '$e',
        onRetry: onRetryFortune,
      ),
      data: (fortune) {
        final profile = profileAsync.asData?.value;
        return FortuneCard(
          fortune: fortune,
          faceReading: face,
          profile: profile,
          hideDailyFortune: true,
        );
      },
    );
  }
}

class _LoadingCard extends StatelessWidget {
  final String label;
  const _LoadingCard({required this.label});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(label, style: const TextStyle(color: Colors.white70)),
          ],
        ),
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorCard({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '결과를 불러오지 못했어요',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('다시 시도')),
          ],
        ),
      ),
    );
  }
}

class _MissingCard extends StatelessWidget {
  final VoidCallback onAction;
  const _MissingCard({required this.onAction});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '아직 분석된 관상이 없어요',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onAction,
              child: const Text('사진 찍으러 가기'),
            ),
          ],
        ),
      ),
    );
  }
}
