import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/models/user_profile.dart';
import '../../shared/services/fortune_service.dart';
import '../../shared/services/user_profile_service.dart';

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
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _ProfileSummary(profile: profile),
          const SizedBox(height: 16),
          fortuneAsync.when(
            skipLoadingOnReload: false,
            skipLoadingOnRefresh: false,
            loading: () => const _FortuneCard(child: _LoadingBody()),
            error: (e, _) => _FortuneCard(
              child: _ErrorBody(
                message: '$e',
                onRetry: () => ref.invalidate(dailyFortuneProvider),
              ),
            ),
            data: (f) => _FortuneCard(child: _FortuneBody(fortune: f)),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => context.go('/camera'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            child: const Text('관상 보기'),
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

class _ProfileSummary extends StatelessWidget {
  final UserProfile profile;
  const _ProfileSummary({required this.profile});

  @override
  Widget build(BuildContext context) {
    final d = profile.birthDate;
    final dateStr = '${d.year}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.person_outline, size: 20),
            const SizedBox(width: 12),
            Text('$dateStr · ${profile.gender.label}',
                style: const TextStyle(fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

class _FortuneCard extends StatelessWidget {
  final Widget child;
  const _FortuneCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: child,
      ),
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

class _FortuneBody extends StatelessWidget {
  final DailyFortune fortune;
  const _FortuneBody({required this.fortune});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.auto_awesome, size: 20),
            const SizedBox(width: 8),
            Text('총운 ${fortune.scores.total}',
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 12),
        Text(fortune.fortune, style: const TextStyle(fontSize: 15, height: 1.5)),
        const SizedBox(height: 20),
        Row(
          children: [
            _ScoreItem(label: '재물', value: fortune.scores.wealth),
            _ScoreItem(label: '연애', value: fortune.scores.love),
            _ScoreItem(label: '건강', value: fortune.scores.health),
          ],
        ),
      ],
    );
  }
}

class _ScoreItem extends StatelessWidget {
  final String label;
  final int value;
  const _ScoreItem({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(label,
              style: const TextStyle(fontSize: 12, color: Colors.white60)),
          const SizedBox(height: 4),
          Text('$value', style: const TextStyle(fontSize: 18)),
        ],
      ),
    );
  }
}
