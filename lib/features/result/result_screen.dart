import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/models/face_reading.dart';
import '../../shared/models/user_profile.dart';
import '../../shared/services/fortune_service.dart';
import '../../shared/services/user_profile_service.dart';
import '../../shared/widgets/fortune_card.dart';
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

    return Scaffold(
      appBar: AppBar(
        title: Text(reading != null ? '관상 결과' : '오늘의 운세'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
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
            child: _ShareButton(
              onPressed: _sharing ? null : _onShare,
              busy: _sharing,
            ),
          ),
        ),
      ],
    );
  }
}

class _ShareButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool busy;
  const _ShareButton({required this.onPressed, required this.busy});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [Color(0xFFD4AF37), Color(0xFFF1D77A)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor:
                          AlwaysStoppedAnimation(Color(0xFF0F0B1A)),
                    ),
                  )
                else
                  const Icon(Icons.ios_share,
                      size: 18, color: Color(0xFF0F0B1A)),
                const SizedBox(width: 10),
                Text(
                  busy ? '이미지 만드는 중...' : '공유하기',
                  style: const TextStyle(
                    color: Color(0xFF0F0B1A),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
          ),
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
