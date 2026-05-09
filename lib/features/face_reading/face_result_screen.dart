import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/models/face_reading.dart';
import '../../shared/services/fortune_service.dart';
import '../../shared/services/user_profile_service.dart';
import '../../shared/widgets/fortune_card.dart';
import 'face_reading_controller.dart';

/// 관상 + 일일 운세 통합 결과 화면.
///
/// FortuneCard에 `faceReading`와 `fortune`을 함께 넣어 표시한다.
class FaceResultScreen extends ConsumerWidget {
  const FaceResultScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final faceAsync = ref.watch(resolvedFaceReadingProvider);
    final fortuneAsync = ref.watch(dailyFortuneProvider);
    final profileAsync = ref.watch(userProfileProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('관상 결과'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/home'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              faceAsync.when(
                loading: () => const _LoadingCard(label: '관상 결과 불러오는 중...'),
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
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => context.go('/home'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: const Text('홈으로'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReadingBlock extends ConsumerWidget {
  final FaceReading face;
  final AsyncValue<DailyFortune> fortuneAsync;
  final AsyncValue<dynamic> profileAsync;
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
