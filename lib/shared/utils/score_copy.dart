// 운세 점수에 대응하는 카피 — fortune_card / widget_service 둘 다 사용.
// 점수 → 사용자 친화적 한 줄 표현. 위젯·결과 화면에서 동일한 문장이 보이도록
// 한 곳에 정의.

String scoreHeadline(int total) {
  if (total >= 90) return '오늘은 우주가 너 편이야';
  if (total >= 75) return '흐름이 좋아, 한 발 더 내디뎌';
  if (total >= 60) return '잔잔하지만 단단한 하루';
  if (total >= 45) return '평범 속에 작은 단서가 있어';
  if (total >= 30) return '조심조심, 무리는 금물';
  return '오늘은 쉬어가도 괜찮아';
}

String scoreSubline(int total) {
  if (total >= 75) return '기회가 보이면 망설이지 말 것';
  if (total >= 50) return '기본기로도 충분한 하루';
  if (total >= 30) return '기대치는 살짝 낮춰도 OK';
  return '컨디션 회복이 곧 운';
}

String todayLabelKR() {
  final now = DateTime.now();
  return '${now.year}.${now.month.toString().padLeft(2, '0')}.${now.day.toString().padLeft(2, '0')}';
}
