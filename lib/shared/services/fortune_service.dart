import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_profile.dart';
import '../utils/score_copy.dart';
import 'user_profile_service.dart';
import 'widget_service.dart';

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

  Map<String, dynamic> toJson() => {
        'wealth': wealth,
        'love': love,
        'health': health,
        'total': total,
      };
}

class DailyFortune {
  final String fortune;
  final FortuneScores scores;

  /// AI가 생성한 한 줄 헤드라인. 구버전 캐시엔 없을 수 있음 → null.
  final String? headline;

  /// AI가 생성한 한 줄 서브라인. 구버전 캐시엔 없을 수 있음 → null.
  final String? subline;

  const DailyFortune({
    required this.fortune,
    required this.scores,
    this.headline,
    this.subline,
  });

  /// UI에 표시할 헤드라인. AI 생성본이 있으면 그걸, 없으면 점수 기반 fallback.
  String get displayHeadline => headline ?? scoreHeadline(scores.total);

  /// UI에 표시할 서브라인. 같은 fallback 정책.
  String get displaySubline => subline ?? scoreSubline(scores.total);

  factory DailyFortune.fromJson(Map<String, dynamic> json) => DailyFortune(
        fortune: json['fortune'] as String,
        headline: json['headline'] as String?,
        subline: json['subline'] as String?,
        scores: FortuneScores.fromJson(
          Map<String, dynamic>.from(json['scores'] as Map),
        ),
      );

  Map<String, dynamic> toJson() => {
        'fortune': fortune,
        if (headline != null) 'headline': headline,
        if (subline != null) 'subline': subline,
        'scores': scores.toJson(),
      };
}

class FortuneService {
  static const _cacheKey = 'daily_fortune_cache_v1';

  final FirebaseFunctions _functions =
      FirebaseFunctions.instanceFor(region: 'asia-northeast3');

  Future<DailyFortune> generateDailyFortune(UserProfile profile) async {
    final today = _todayInKorea();

    final cached = await _readLocalCache(today);
    if (cached != null) {
      debugPrint('[fortune] local cache hit for $today');
      await WidgetService().updateFortune(cached);
      return cached;
    }

    final result = await _callFunction(profile);
    await _writeLocalCache(today, result);
    await WidgetService().updateFortune(result);
    return result;
  }

  /// 캐시 무시하고 강제로 새로 호출. 운세 새로고침 버튼용.
  Future<DailyFortune> refreshDailyFortune(UserProfile profile) async {
    final today = _todayInKorea();
    final result = await _callFunction(profile);
    await _writeLocalCache(today, result);
    await WidgetService().updateFortune(result);
    return result;
  }

  /// 로컬 운세 캐시 삭제. 프로필 리셋 시 사용.
  Future<void> clearLocalCache() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cacheKey);
  }

  Future<DailyFortune> _callFunction(UserProfile profile) async {
    final auth = FirebaseAuth.instance.currentUser;
    debugPrint('[fortune] calling fn — uid=${auth?.uid ?? "NULL"}, '
        'isAnonymous=${auth?.isAnonymous ?? "?"}');
    final callable = _functions.httpsCallable('dailyFortune');
    try {
      final result = await callable.call<dynamic>({
        'birthDate': profile.birthDate.toIso8601String(),
        'gender': profile.gender.name,
        if (profile.birthTime != null)
          'birthTime':
              '${profile.birthTime!.hour}:${profile.birthTime!.minute}',
      });
      debugPrint('[fortune] fn ok');
      final data = Map<String, dynamic>.from(result.data as Map);
      return DailyFortune.fromJson(data);
    } catch (e, st) {
      debugPrint('[fortune] fn error — $e\n$st');
      rethrow;
    }
  }

  /// YYYY-MM-DD in Asia/Seoul (KST = UTC+9). 한국 자정 기준 날짜 경계.
  String _todayInKorea() {
    final kr = DateTime.now().toUtc().add(const Duration(hours: 9));
    final m = kr.month.toString().padLeft(2, '0');
    final d = kr.day.toString().padLeft(2, '0');
    return '${kr.year}-$m-$d';
  }

  Future<DailyFortune?> _readLocalCache(String date) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      if (map['date'] != date) return null;
      return DailyFortune.fromJson(
        Map<String, dynamic>.from(map['fortune'] as Map),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeLocalCache(String date, DailyFortune fortune) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cacheKey,
      jsonEncode({'date': date, 'fortune': fortune.toJson()}),
    );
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
