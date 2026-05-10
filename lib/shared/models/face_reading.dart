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
  /// 이미지 로드 실패 시 fallback으로도 사용.
  String get emoji => _emojiMap[category] ?? '✨';

  /// 카테고리에 대응하는 일러스트 PNG의 asset 경로.
  /// 매핑 없으면 null → UI는 emoji fallback 사용.
  String? get imageAsset {
    final file = _imageFileMap[category];
    return file == null ? null : 'assets/face_categories/$file';
  }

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

  // 한글 카테고리 → 영문 파일명. 인코딩 안전성 위해 영문으로 저장.
  static const Map<String, String> _imageFileMap = {
    '강아지상': 'puppy.png',
    '고양이상': 'cat.png',
    '여우상': 'fox.png',
    '토끼상': 'rabbit.png',
    '사슴상': 'deer.png',
    '말상': 'horse.png',
    '곰상': 'bear.png',
    '호랑이상': 'tiger.png',
    '늑대상': 'wolf.png',
    '용상': 'dragon.png',
    '학상': 'crane.png',
    '원숭이상': 'monkey.png',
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
