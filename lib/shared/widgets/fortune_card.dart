import 'package:flutter/material.dart';

import '../models/face_reading.dart';
import '../models/user_profile.dart';
import '../services/fortune_service.dart' show DailyFortune;

/// FortuneCard 사용 컨텍스트. 같은 데이터지만 화면에 따라 레이아웃·정보량이 다름.
enum FortuneCardVariant {
  /// 홈 화면 — 최소 정보, 액션 버튼은 외부 (이 위젯 안에 넣지 않음).
  home,

  /// 결과 화면 — 전체 정보 (관상 + 운세 + 점수).
  result,

  /// 공유 캡처용 — 브랜드 워터마크 포함, 인스타 정사각형 (1:1) 비율.
  /// RepaintBoundary로 감싸서 이미지로 export하는 용도.
  sharePreview,
}

/// 운세 결과 카드. Track 1 (관상)과 Track 2 (결과 카드 + 공유)가 공통으로 사용.
///
/// **Spec (분기 전 합의):**
/// - 일일 운세만 표시할 때: `faceReading == null`
/// - 관상 + 일일 운세 함께 표시할 때: `faceReading` 채움
/// - `variant`에 따라 시각적 밀도와 추가 요소가 달라짐
/// - 시각 구현(레이아웃·색·타이포·애니메이션)은 Track 2의 책임
class FortuneCard extends StatelessWidget {
  final DailyFortune fortune;
  final FaceReading? faceReading;
  final FortuneCardVariant variant;
  final UserProfile? profile;

  const FortuneCard({
    super.key,
    required this.fortune,
    this.faceReading,
    this.variant = FortuneCardVariant.result,
    this.profile,
  });

  @override
  Widget build(BuildContext context) {
    // TODO(Track 2): 본격적인 시각 구현. 현재는 기본 placeholder.
    // - variant별 레이아웃 분기
    // - 공유 모드용 1:1 비율 + 워터마크
    // - 점수 시각화 (그래프, 원형 게이지 등)
    // - 다크 보라/금 톤에 맞춘 그라데이션·구분선
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (faceReading != null) ...[
              Text(faceReading!.category,
                  style: const TextStyle(fontSize: 18)),
              const SizedBox(height: 8),
              Text(faceReading!.description,
                  style: const TextStyle(fontSize: 14)),
              const Divider(height: 24),
            ],
            Text('총운 ${fortune.scores.total}',
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Text(fortune.fortune, style: const TextStyle(fontSize: 15)),
            const SizedBox(height: 16),
            Row(
              children: [
                _MiniScore(label: '재물', value: fortune.scores.wealth),
                _MiniScore(label: '연애', value: fortune.scores.love),
                _MiniScore(label: '건강', value: fortune.scores.health),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniScore extends StatelessWidget {
  final String label;
  final int value;
  const _MiniScore({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(label,
              style: const TextStyle(fontSize: 12, color: Colors.white60)),
          const SizedBox(height: 4),
          Text('$value', style: const TextStyle(fontSize: 16)),
        ],
      ),
    );
  }
}
