import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/models/face_reading.dart';
import 'face_reading_service.dart';

/// 분석 결과를 화면 사이에 전달하기 위한 in-memory holder.
///
/// 분석 직후에는 이 값에 담겨 있고, 캐시 히트 진입이라면 비어 있다 →
/// 결과 화면이 비어 있는 걸 발견하면 Firestore 캐시(`fetchCached`)를 fallback으로 읽는다.
class FaceReadingController extends Notifier<FaceReading?> {
  @override
  FaceReading? build() => null;

  void set(FaceReading reading) => state = reading;
  void clear() => state = null;
}

final faceReadingResultProvider =
    NotifierProvider<FaceReadingController, FaceReading?>(
  FaceReadingController.new,
);

/// 결과 화면 진입 시 사용 — in-memory에 값이 있으면 그걸, 없으면 Firestore 캐시를 읽는다.
final resolvedFaceReadingProvider = FutureProvider<FaceReading?>((ref) async {
  final inMemory = ref.read(faceReadingResultProvider);
  if (inMemory != null) return inMemory;
  return ref.read(faceReadingServiceProvider).fetchCached();
});
