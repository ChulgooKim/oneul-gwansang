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

/// 결과 화면 — 일일 운세 + (있다면) 관상 분석을 한 카드에 펼쳐 보여준다.
///
/// 라우터 진입:
/// - `/result` (운세만)
/// - `/result` + go_router `extra: FaceReading` (관상 + 운세)
class ResultScreen extends ConsumerWidget {
  final FaceReading? faceReading;
  const ResultScreen({super.key, this.faceReading});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // go_router extra로 FaceReading이 들어왔을 가능성도 처리.
    final extra = GoRouterState.of(context).extra;
    final FaceReading? reading =
        faceReading ?? (extra is FaceReading ? extra : null);

    final fortuneAsync = ref.watch(dailyFortuneProvider);
    final profileAsync = ref.watch(userProfileProvider);

    // 시스템 뒤로가기를 가로채서 앱이 종료되는 대신 홈으로 이동.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        context.go('/home');
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(reading != null ? '관상 결과' : '오늘의 운세'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.go('/home'),
          ),
        ),
        body: fortuneAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => _ErrorBody(
            message: '$e',
            onRetry: () => ref.invalidate(dailyFortuneProvider),
          ),
          data: (fortune) {
            final profile = profileAsync.asData?.value;
            return _ResultBody(
              fortune: fortune,
              faceReading: reading,
              profile: profile,
            );
          },
        ),
      ),
    );
  }
}

class _ResultBody extends StatefulWidget {
  final DailyFortune fortune;
  final FaceReading? faceReading;
  final UserProfile? profile;

  const _ResultBody({
    required this.fortune,
    required this.faceReading,
    required this.profile,
  });

  @override
  State<_ResultBody> createState() => _ResultBodyState();
}

class _ResultBodyState extends State<_ResultBody> {
  bool _sharing = false;

  Future<void> _onShare() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      await FortuneShareService().shareFortuneCard(
        fortune: widget.fortune,
        faceReading: widget.faceReading,
        profile: widget.profile,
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
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 120),
          children: [
            FortuneCard(
              fortune: widget.fortune,
              faceReading: widget.faceReading,
              profile: widget.profile,
              variant: FortuneCardVariant.result,
            ),
            const SizedBox(height: 16),
            Center(
              child: Text(
                '결과는 매일 자정에 갱신돼요',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        Positioned(
          left: 20,
          right: 20,
          bottom: 20,
          child: SafeArea(
            top: false,
            child: FortuneShareButton(
              onPressed: _sharing ? null : _onShare,
              busy: _sharing,
            ),
          ),
        ),
      ],
    );
  }
}

class _ErrorBody extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorBody({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 48, color: Colors.white38),
            const SizedBox(height: 16),
            const Text('운세를 불러오지 못했어요',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('다시 시도')),
          ],
        ),
      ),
    );
  }
}
