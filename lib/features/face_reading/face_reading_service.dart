import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/models/face_reading.dart';

/// 관상 분석 파이프라인 래퍼.
///
/// 1. 얼굴 사진을 `face_temp/{uid}/{ts}.jpg`에 업로드
/// 2. `analyzeFace` 콜러블 호출 (서버에서 분석 후 사진 즉시 삭제)
/// 3. `FaceReading` 반환
///
/// 캐시는 `users/{uid}/faceReading/result` 도큐먼트 — 얼굴은 매일 변하지 않으므로
/// uid 단위로만 캐싱한다.
class FaceReadingService {
  final FirebaseFunctions _functions =
      FirebaseFunctions.instanceFor(region: 'asia-northeast3');
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// 사진 없이 Firestore 캐시만 직접 조회. 캐시 미스면 `null`.
  ///
  /// 카메라 화면에 진입하기 전에 먼저 호출해서, 이미 분석된 사용자에게는
  /// 사진 촬영을 다시 요구하지 않도록 한다.
  Future<FaceReading?> fetchCached() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('로그인이 필요합니다');
    }
    final snap = await _firestore
        .collection('users')
        .doc(user.uid)
        .collection('faceReading')
        .doc('result')
        .get();
    if (!snap.exists) return null;
    final data = snap.data();
    if (data == null) return null;
    final category = data['category'];
    final description = data['description'];
    if (category is! String || description is! String) return null;
    return FaceReading(category: category, description: description);
  }

  /// 얼굴 사진 → 업로드 → 분석 → 결과.
  ///
  /// 서버는 분석 직후 Storage 객체를 즉시 삭제한다 (개인정보 보호 요구).
  Future<FaceReading> analyzeFromFile(File imageFile) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('로그인이 필요합니다');
    }
    final uid = user.uid;
    final ts = DateTime.now().millisecondsSinceEpoch;

    final extension = _extensionOf(imageFile.path);
    final storagePath = 'face_temp/$uid/$ts$extension';
    final ref = _storage.ref(storagePath);

    debugPrint('[face] uploading → $storagePath (${await imageFile.length()} bytes)');

    await ref.putFile(
      imageFile,
      SettableMetadata(contentType: _contentTypeFor(extension)),
    );

    debugPrint('[face] upload complete, calling analyzeFace');

    try {
      final callable = _functions.httpsCallable('analyzeFace');
      final result = await callable.call<dynamic>({
        'storagePath': storagePath,
      });
      debugPrint('[face] fn ok — data=${result.data}');
      final data = Map<String, dynamic>.from(result.data as Map);
      return FaceReading.fromJson(data);
    } catch (e, st) {
      debugPrint('[face] fn error — $e\n$st');
      // 함수가 도중에 실패해 삭제를 못 했을 수 있으니 클라이언트가 정리 시도
      try {
        await ref.delete();
      } catch (_) {
        // 이미 삭제됐거나 권한 문제 — 무시
      }
      rethrow;
    }
  }

  String _extensionOf(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return '.png';
    if (lower.endsWith('.webp')) return '.webp';
    return '.jpg';
  }

  String _contentTypeFor(String extension) {
    switch (extension) {
      case '.png':
        return 'image/png';
      case '.webp':
        return 'image/webp';
      default:
        return 'image/jpeg';
    }
  }
}

final faceReadingServiceProvider = Provider((_) => FaceReadingService());

/// 캐시 조회용 Future provider. 결과는 캐시 미스 → `null`.
final cachedFaceReadingProvider = FutureProvider<FaceReading?>((ref) async {
  return ref.read(faceReadingServiceProvider).fetchCached();
});
