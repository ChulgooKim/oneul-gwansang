import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/models/user_profile.dart';
import '../../shared/services/user_profile_service.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileAsync = ref.watch(userProfileProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('오늘의 운세')),
      body: profileAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('에러: $e')),
        data: (profile) {
          if (profile == null) {
            return const Center(child: Text('프로필이 없습니다'));
          }
          return _HomeContent(profile: profile);
        },
      ),
    );
  }
}

class _HomeContent extends ConsumerWidget {
  final UserProfile profile;
  const _HomeContent({required this.profile});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final birthDate = profile.birthDate;
    final dateStr = '${birthDate.year}-'
        '${birthDate.month.toString().padLeft(2, '0')}-'
        '${birthDate.day.toString().padLeft(2, '0')}';

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('내 정보',
                      style:
                          TextStyle(fontSize: 12, color: Colors.white70)),
                  const SizedBox(height: 8),
                  Text('$dateStr · ${profile.gender.label}',
                      style: const TextStyle(fontSize: 16)),
                  if (profile.birthTime != null)
                    Text('태어난 시간: ${profile.birthTime!.format(context)}',
                        style: const TextStyle(
                            fontSize: 12, color: Colors.white70)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text('오늘의 운세는 곧 만들 예정',
              style: TextStyle(color: Colors.white54)),
          const Spacer(),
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
              if (context.mounted) context.go('/onboarding');
            },
            child: const Text('정보 다시 입력 (개발용)'),
          ),
        ],
      ),
    );
  }
}
