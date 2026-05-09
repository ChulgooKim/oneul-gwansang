/// 관상 분석 결과. Track 1 (관상)에서 생성, Track 2 (결과 카드)가 표시.
/// 얼굴 이미지는 분석 직후 서버에서 즉시 삭제하므로 결과에 포함하지 않음.
class FaceReading {
  /// 관상 카테고리 라벨 (예: "용상", "호상", "학상" 등 — Track 1에서 정의).
  final String category;

  /// 1~2문단 관상 분석 텍스트. 카테고리에 대한 설명 + 운세적 함의.
  final String description;

  const FaceReading({
    required this.category,
    required this.description,
  });

  Map<String, dynamic> toJson() => {
        'category': category,
        'description': description,
      };

  factory FaceReading.fromJson(Map<String, dynamic> json) => FaceReading(
        category: json['category'] as String,
        description: json['description'] as String,
      );
}
