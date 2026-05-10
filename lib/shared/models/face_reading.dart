/// 관상 분석 결과 — 12 동물상 중 하나 + 설명.
/// 얼굴 이미지는 분석 직후 서버에서 즉시 삭제하므로 결과에 포함하지 않음.
class FaceReading {
  /// 12 동물상 중 하나 (서버 enum과 정확히 일치).
  final String category;

  /// 1~2문단 관상 분석 텍스트.
  final String description;

  const FaceReading({
    required this.category,
    required this.description,
  });

  /// 카테고리에 대응하는 시스템 이모지. 알 수 없는 카테고리면 ✨.
  /// 추후 커스텀 일러스트로 교체할 때 같은 키로 이미지 매핑하면 됨.
  String get emoji => _emojiMap[category] ?? '✨';

  static const Map<String, String> _emojiMap = {
    '강아지상': '🐶',
    '고양이상': '🐱',
    '여우상': '🦊',
    '토끼상': '🐰',
    '사슴상': '🦌',
    '말상': '🐴',
    '곰상': '🐻',
    '호랑이상': '🐯',
    '늑대상': '🐺',
    '용상': '🐲',
    '학상': '🦢',
    '원숭이상': '🐵',
  };

  Map<String, dynamic> toJson() => {
        'category': category,
        'description': description,
      };

  factory FaceReading.fromJson(Map<String, dynamic> json) => FaceReading(
        category: json['category'] as String,
        description: json['description'] as String,
      );
}
