import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import '../utils/score_copy.dart';
import 'fortune_service.dart';

/// 안드로이드 홈 위젯에 운세 데이터를 동기화하는 서비스.
///
/// 호출 시점: 일일 운세를 가져오거나 캐시 적중할 때마다. 매 호출마다
/// 모든 변종 위젯 (총점만 / 4점수 / 총점+헤드라인) 업데이트 트리거.
///
/// 위젯이 폰에 추가돼있지 않아도 saveWidgetData/updateWidget는 안전 (no-op).
class WidgetService {
  static const _appPackage = 'com.kcgkyg.fortune_app';

  // Android receiver 클래스 — AndroidManifest의 receiver name과 정확히 일치해야 함.
  static const _widgetTotal = '$_appPackage.WidgetTotal';
  static const _widgetSubScores = '$_appPackage.WidgetSubScores';
  static const _widgetHeadline = '$_appPackage.WidgetHeadline';

  Future<void> updateFortune(DailyFortune fortune) async {
    try {
      final scores = fortune.scores;
      await Future.wait([
        HomeWidget.saveWidgetData<int>('total', scores.total),
        HomeWidget.saveWidgetData<int>('wealth', scores.wealth),
        HomeWidget.saveWidgetData<int>('love', scores.love),
        HomeWidget.saveWidgetData<int>('health', scores.health),
        HomeWidget.saveWidgetData<String>(
          'headline',
          scoreHeadline(scores.total),
        ),
        HomeWidget.saveWidgetData<String>(
          'subline',
          scoreSubline(scores.total),
        ),
        HomeWidget.saveWidgetData<String>('dateLabel', todayLabelKR()),
      ]);

      await Future.wait([
        HomeWidget.updateWidget(
          name: 'WidgetTotal',
          androidName: _widgetTotal,
        ),
        HomeWidget.updateWidget(
          name: 'WidgetSubScores',
          androidName: _widgetSubScores,
        ),
        HomeWidget.updateWidget(
          name: 'WidgetHeadline',
          androidName: _widgetHeadline,
        ),
      ]);
      debugPrint('[widget] synced total=${scores.total}');
    } catch (e) {
      debugPrint('[widget] sync failed: $e');
    }
  }
}

final widgetServiceProvider = Provider((_) => WidgetService());
