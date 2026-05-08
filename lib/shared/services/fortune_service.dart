import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user_profile.dart';
import 'user_profile_service.dart';

class FortuneScores {
  final int wealth;
  final int love;
  final int health;
  final int total;

  const FortuneScores({
    required this.wealth,
    required this.love,
    required this.health,
    required this.total,
  });

  factory FortuneScores.fromJson(Map<String, dynamic> json) => FortuneScores(
        wealth: (json['wealth'] as num).toInt(),
        love: (json['love'] as num).toInt(),
        health: (json['health'] as num).toInt(),
        total: (json['total'] as num).toInt(),
      );
}

class DailyFortune {
  final String fortune;
  final FortuneScores scores;

  const DailyFortune({required this.fortune, required this.scores});

  factory DailyFortune.fromJson(Map<String, dynamic> json) => DailyFortune(
        fortune: json['fortune'] as String,
        scores: FortuneScores.fromJson(
          Map<String, dynamic>.from(json['scores'] as Map),
        ),
      );
}

class FortuneService {
  final FirebaseFunctions _functions =
      FirebaseFunctions.instanceFor(region: 'asia-northeast3');

  Future<DailyFortune> generateDailyFortune(UserProfile profile) async {
    final callable = _functions.httpsCallable('generateDailyFortune');
    final result = await callable.call<dynamic>({
      'birthDate': profile.birthDate.toIso8601String(),
      'gender': profile.gender.name,
      if (profile.birthTime != null)
        'birthTime':
            '${profile.birthTime!.hour}:${profile.birthTime!.minute}',
    });
    final data = Map<String, dynamic>.from(result.data as Map);
    return DailyFortune.fromJson(data);
  }
}

final fortuneServiceProvider = Provider((_) => FortuneService());

final dailyFortuneProvider = FutureProvider<DailyFortune>((ref) async {
  final profile = await ref.watch(userProfileProvider.future);
  if (profile == null) {
    throw StateError('프로필이 설정되지 않았습니다');
  }
  return ref.read(fortuneServiceProvider).generateDailyFortune(profile);
});
