import 'package:flutter/material.dart';

import '../models/face_reading.dart';
import '../models/user_profile.dart';
import '../services/fortune_service.dart' show DailyFortune, FortuneScores;
import '../utils/score_copy.dart';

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

// ---- Color tokens (theme 확장; AppTheme의 보라/금 톤과 일관) ---------------

const _gold = Color(0xFFD4AF37);
const _goldSoft = Color(0xFFF1D77A);
const _purple = Color(0xFF6B46C1);
const _purpleDeep = Color(0xFF2A1B4A);
const _ink = Color(0xFF0F0B1A);
const _surface = Color(0xFF1A1424);

/// 운세 결과 카드. Track 1 (관상)과 Track 2 (결과 카드 + 공유)가 공통으로 사용.
///
/// **Spec (분기 전 합의):**
/// - 일일 운세만 표시할 때: `faceReading == null`
/// - 관상 + 일일 운세 함께 표시할 때: `faceReading` 채움
/// - `variant`에 따라 시각적 밀도와 추가 요소가 달라짐
class FortuneCard extends StatelessWidget {
  final DailyFortune fortune;
  final FaceReading? faceReading;
  final FortuneCardVariant variant;
  final UserProfile? profile;

  /// 관상 결과 화면처럼 일일 운세를 숨기고 관상만 강조하고 싶을 때 true.
  /// home 변종에는 영향 없음 (애초에 daily-only).
  final bool hideDailyFortune;

  const FortuneCard({
    super.key,
    required this.fortune,
    this.faceReading,
    this.variant = FortuneCardVariant.result,
    this.profile,
    this.hideDailyFortune = false,
  });

  @override
  Widget build(BuildContext context) {
    switch (variant) {
      case FortuneCardVariant.home:
        return _HomeCard(fortune: fortune, profile: profile);
      case FortuneCardVariant.result:
        return _ResultCard(
          fortune: fortune,
          faceReading: faceReading,
          profile: profile,
          hideDailyFortune: hideDailyFortune,
        );
      case FortuneCardVariant.sharePreview:
        return _SharePreviewCard(
          fortune: fortune,
          faceReading: faceReading,
          profile: profile,
          hideDailyFortune: hideDailyFortune,
        );
    }
  }
}

// ---------------------------------------------------------------------------
// HOME — 컴팩트, 점수 강조 + 본문 1줄 미리보기
// ---------------------------------------------------------------------------

class _HomeCard extends StatelessWidget {
  final DailyFortune fortune;
  final UserProfile? profile;
  const _HomeCard({required this.fortune, this.profile});

  @override
  Widget build(BuildContext context) {
    return _CardShell(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _ScoreBadge(score: fortune.scores.total, size: 78),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _EyebrowLabel('오늘의 총운'),
                    const SizedBox(height: 4),
                    Text(
                      scoreHeadline(fortune.scores.total),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            fortune.fortune,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 14,
              height: 1.55,
            ),
          ),
          const SizedBox(height: 16),
          _ScoreBars(scores: fortune.scores, compact: true),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                '자세히 보기',
                style: TextStyle(
                  color: _goldSoft,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.arrow_forward, size: 14, color: _goldSoft),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// RESULT — 전체 정보
// ---------------------------------------------------------------------------

class _ResultCard extends StatelessWidget {
  final DailyFortune fortune;
  final FaceReading? faceReading;
  final UserProfile? profile;
  final bool hideDailyFortune;

  const _ResultCard({
    required this.fortune,
    this.faceReading,
    this.profile,
    this.hideDailyFortune = false,
  });

  @override
  Widget build(BuildContext context) {
    final showDaily = !hideDailyFortune;
    return _CardShell(
      padding: const EdgeInsets.fromLTRB(22, 26, 22, 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 일일 운세 헤더 (점수 + 한 줄 평) — 관상-only 화면에선 숨김
          if (showDaily) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _ScoreBadge(score: fortune.scores.total, size: 92),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _EyebrowLabel('오늘의 총운'),
                      const SizedBox(height: 6),
                      Text(
                        scoreHeadline(fortune.scores.total),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        scoreSubline(fortune.scores.total),
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (profile != null) ...[
              const SizedBox(height: 16),
              _ProfileChip(profile: profile!),
            ],
            const SizedBox(height: 22),
            const _SectionDivider(),
            const SizedBox(height: 18),
          ] else if (profile != null) ...[
            // 관상-only일 때는 가벼운 프로필 칩만 상단에
            _ProfileChip(profile: profile!),
            const SizedBox(height: 18),
          ],

          // 관상 결과
          if (faceReading != null) _FaceReadingSection(reading: faceReading!),

          // 일일 운세 본문 + 세부 점수 — 관상-only 화면에선 숨김
          if (showDaily) ...[
            if (faceReading != null) ...[
              const SizedBox(height: 22),
              const _SectionDivider(),
              const SizedBox(height: 18),
            ],
            const _SectionHeading(label: '오늘의 운세', icon: Icons.auto_awesome),
            const SizedBox(height: 10),
            Text(
              fortune.fortune,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                height: 1.7,
              ),
            ),
            const SizedBox(height: 22),
            const _SectionHeading(
                label: '세부 점수', icon: Icons.bar_chart_rounded),
            const SizedBox(height: 12),
            _ScoreBars(scores: fortune.scores),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// SHARE PREVIEW — 1:1, 워터마크
// ---------------------------------------------------------------------------

class _SharePreviewCard extends StatelessWidget {
  final DailyFortune fortune;
  final FaceReading? faceReading;
  final UserProfile? profile;
  final bool hideDailyFortune;

  const _SharePreviewCard({
    required this.fortune,
    this.faceReading,
    this.profile,
    this.hideDailyFortune = false,
  });

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 9 / 16,
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF1B1030), _ink, Color(0xFF15102A)],
            stops: [0, 0.55, 1],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -80,
              right: -80,
              child:
                  _GlowBlob(color: _purple.withValues(alpha: 0.45), size: 280),
            ),
            Positioned(
              bottom: -100,
              left: -60,
              child: _GlowBlob(color: _gold.withValues(alpha: 0.18), size: 260),
            ),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(color: _gold.withValues(alpha: 0.35)),
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 28, 26, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top brand + date
                  Row(
                    children: [
                      const _BrandMark(),
                      const Spacer(),
                      Text(
                        todayLabelKR(),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.55),
                          fontSize: 12,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // 일일 운세 헤더 — 관상 공유에선 숨김
                  if (!hideDailyFortune) ...[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        _ScoreBadge(
                          score: fortune.scores.total,
                          size: 108,
                          labelSize: 11,
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const _EyebrowLabel('오늘의 총운'),
                              const SizedBox(height: 6),
                              Text(
                                scoreHeadline(fortune.scores.total),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  height: 1.25,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),
                    const _SectionDivider(),
                    const SizedBox(height: 18),
                  ],

                  // 관상 결과 (있을 때만)
                  if (faceReading != null) ...[
                    Center(
                      child: _AnimalBadge(
                        emoji: faceReading!.emoji,
                        label: faceReading!.category,
                        imageAsset: faceReading!.imageAsset,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      faceReading!.description,
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        height: 1.6,
                      ),
                    ),
                    if (!hideDailyFortune) ...[
                      const SizedBox(height: 18),
                      const _SectionDivider(),
                      const SizedBox(height: 18),
                    ],
                  ],

                  // 일일 운세 본문 + 세부 점수 — 관상 공유에선 숨김
                  if (!hideDailyFortune) ...[
                    const _SectionHeading(
                      label: '오늘의 운세',
                      icon: Icons.auto_awesome,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      fortune.fortune,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.7,
                      ),
                    ),
                    const Spacer(),
                    _ScoreBars(
                      scores: fortune.scores,
                      compact: true,
                      onDark: true,
                    ),
                  ] else
                    const Spacer(),
                  const SizedBox(height: 18),

                  // Watermark
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: _gold,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '오늘의 관상 · 매일 새 운세',
                        style: TextStyle(
                          color: _goldSoft.withValues(alpha: 0.9),
                          fontSize: 12,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 공통 빌딩 블록
// ---------------------------------------------------------------------------

class _CardShell extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const _CardShell({required this.child, required this.padding});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_surface, _purpleDeep],
          stops: [0.0, 1.0],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _gold.withValues(alpha: 0.18)),
        boxShadow: [
          BoxShadow(
            color: _purple.withValues(alpha: 0.25),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// 점수 원형 뱃지 — 그라데이션 링 + 가운데 숫자.
class _ScoreBadge extends StatelessWidget {
  final int score;
  final double size;
  final double? labelSize;
  const _ScoreBadge({required this.score, this.size = 92, this.labelSize});

  @override
  Widget build(BuildContext context) {
    final clamped = score.clamp(0, 100);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 백그라운드 링
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              value: 1,
              strokeWidth: size * 0.07,
              valueColor: AlwaysStoppedAnimation(
                Colors.white.withValues(alpha: 0.08),
              ),
            ),
          ),
          // 진행 링 (점수 비율)
          SizedBox(
            width: size,
            height: size,
            child: CircularProgressIndicator(
              value: clamped / 100,
              strokeWidth: size * 0.07,
              valueColor: const AlwaysStoppedAnimation(_gold),
              backgroundColor: Colors.transparent,
            ),
          ),
          // 안쪽 원
          Container(
            width: size * 0.78,
            height: size * 0.78,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  _purple.withValues(alpha: 0.55),
                  _purpleDeep.withValues(alpha: 0.85),
                ],
              ),
              boxShadow: [
                BoxShadow(
                  color: _gold.withValues(alpha: 0.2),
                  blurRadius: 14,
                ),
              ],
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$clamped',
                style: TextStyle(
                  color: _goldSoft,
                  fontSize: size * 0.42,
                  fontWeight: FontWeight.w900,
                  height: 1,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '점',
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: labelSize ?? size * 0.13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScoreBars extends StatelessWidget {
  final FortuneScores scores;
  final bool compact;
  final bool onDark;
  const _ScoreBars({
    required this.scores,
    this.compact = false,
    this.onDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final items = <_ScoreRow>[
      _ScoreRow(label: '재물', value: scores.wealth, icon: Icons.savings_outlined),
      _ScoreRow(label: '연애', value: scores.love, icon: Icons.favorite_border),
      _ScoreRow(label: '건강', value: scores.health, icon: Icons.spa_outlined),
      _ScoreRow(label: '총운', value: scores.total, icon: Icons.auto_awesome),
    ];
    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          items[i].build(compact: compact, onDark: onDark),
          if (i != items.length - 1) SizedBox(height: compact ? 8 : 12),
        ],
      ],
    );
  }
}

class _ScoreRow {
  final String label;
  final int value;
  final IconData icon;
  const _ScoreRow({
    required this.label,
    required this.value,
    required this.icon,
  });

  Widget build({required bool compact, required bool onDark}) {
    final clamped = value.clamp(0, 100);
    final barHeight = compact ? 6.0 : 8.0;
    return Row(
      children: [
        Icon(icon, size: 14, color: _goldSoft.withValues(alpha: 0.85)),
        const SizedBox(width: 8),
        SizedBox(
          width: 32,
          child: Text(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: compact ? 12 : 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(barHeight),
            child: Stack(
              children: [
                Container(
                  height: barHeight,
                  color: Colors.white.withValues(alpha: onDark ? 0.08 : 0.06),
                ),
                FractionallySizedBox(
                  widthFactor: clamped / 100,
                  child: Container(
                    height: barHeight,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [_gold, _goldSoft],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 30,
          child: Text(
            '$clamped',
            textAlign: TextAlign.right,
            style: TextStyle(
              color: Colors.white,
              fontSize: compact ? 12 : 13,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}

class _SectionDivider extends StatelessWidget {
  const _SectionDivider();
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _gold.withValues(alpha: 0),
            _gold.withValues(alpha: 0.35),
            _gold.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String label;
  final IconData icon;
  const _SectionHeading({required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: _goldSoft),
        const SizedBox(width: 8),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }
}

class _EyebrowLabel extends StatelessWidget {
  final String text;
  const _EyebrowLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        color: _goldSoft.withValues(alpha: 0.85),
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.6,
      ),
    );
  }
}

class _ProfileChip extends StatelessWidget {
  final UserProfile profile;
  const _ProfileChip({required this.profile});

  @override
  Widget build(BuildContext context) {
    final d = profile.birthDate;
    final dateStr =
        '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cake_outlined, size: 14, color: Colors.white70),
          const SizedBox(width: 6),
          Text(
            '$dateStr · ${profile.gender.label}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _FaceReadingSection extends StatelessWidget {
  final FaceReading reading;
  const _FaceReadingSection({required this.reading});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            Icon(Icons.face_retouching_natural, size: 16, color: _goldSoft),
            SizedBox(width: 8),
            Text(
              '관상',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        // 큰 동물상 이모지 뱃지 + 카테고리 라벨
        Center(
          child: _AnimalBadge(
            emoji: reading.emoji,
            label: reading.category,
            imageAsset: reading.imageAsset,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          reading.description,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            height: 1.7,
          ),
        ),
      ],
    );
  }
}

/// 12 동물상 일러스트 + 카테고리 라벨을 담은 큰 뱃지.
/// 일러스트가 누락됐거나 로드 실패면 시스템 이모지로 fallback.
class _AnimalBadge extends StatelessWidget {
  final String emoji;
  final String label;
  final String? imageAsset;
  const _AnimalBadge({
    required this.emoji,
    required this.label,
    this.imageAsset,
  });

  @override
  Widget build(BuildContext context) {
    final asset = imageAsset;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 140,
          height: 140,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                _gold.withValues(alpha: 0.35),
                _purple.withValues(alpha: 0.25),
                Colors.transparent,
              ],
              stops: const [0, 0.6, 1],
            ),
            border: Border.all(color: _gold.withValues(alpha: 0.5), width: 1.5),
          ),
          clipBehavior: Clip.antiAlias,
          alignment: Alignment.center,
          child: asset != null
              ? Image.asset(
                  asset,
                  width: 132,
                  height: 132,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      Text(emoji, style: const TextStyle(fontSize: 80)),
                )
              : Text(emoji, style: const TextStyle(fontSize: 80)),
        ),
        const SizedBox(height: 12),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [_gold, _goldSoft],
            ),
            boxShadow: [
              BoxShadow(
                color: _gold.withValues(alpha: 0.4),
                blurRadius: 12,
              ),
            ],
          ),
          child: const Icon(Icons.auto_awesome, size: 14, color: _ink),
        ),
        const SizedBox(width: 10),
        const Text(
          '오늘의 관상',
          style: TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
          ),
        ),
      ],
    );
  }
}

class _GlowBlob extends StatelessWidget {
  final Color color;
  final double size;
  const _GlowBlob({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

// score_copy.dart의 공개 함수를 그대로 사용 (위젯과도 공유).
