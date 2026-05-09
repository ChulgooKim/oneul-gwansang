import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/models/user_profile.dart';
import '../../shared/services/fortune_service.dart';
import '../../shared/services/user_profile_service.dart';
import '../../shared/widgets/fortune_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('오늘의 운세'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '운세 다시 받기',
            onPressed: () => ref.invalidate(dailyFortuneProvider),
          ),
        ],
      ),
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('프로필 에러: $e')),
        data: (profile) {
          if (profile == null) {
            return const Center(child: Text('프로필이 없습니다'));
          }
          return _HomeBody(profile: profile);
        },
      ),
    );
  }
}

class _HomeBody extends ConsumerWidget {
  final UserProfile profile;
  const _HomeBody({required this.profile});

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
              onTap: () => context.go('/result'),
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
          const SizedBox(height: 8),
          TextButton(
            onPressed: () async {
              await ref.read(userProfileServiceProvider).clear();
              ref.invalidate(userProfileProvider);
              ref.invalidate(dailyFortuneProvider);
              if (context.mounted) context.go('/onboarding');
            },
            child: const Text('정보 다시 입력 (개발용)'),
          ),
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
