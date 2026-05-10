import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/models/face_reading.dart';

/// 관상 분석 파이프라인 래퍼.
///
/// 1. 얼굴 사진을 `face_temp/{uid}/{ts}.jpg`에 업로드
/// 2. `analyzeFace` 콜러블 호출 (서버에서 분석 후 사진 즉시 삭제)
/// 3. `FaceReading` 반환
///
/// 서버 캐시는 `users/{uid}/faceReading/result` 에 저장되지만 현재 NOT_FOUND로 깨져 있어
/// 클라이언트(SharedPreferences)에 미러링한다. 키는 uid별로 분리해서
/// 디바이스를 다른 사용자가 써도 캐시가 섞이지 않게.
class FaceReadingService {
  static const _cachePrefix = 'face_reading_cache_v1_';

  final FirebaseFunctions _functions =
      FirebaseFunctions.instanceFor(region: 'asia-northeast3');
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// 캐시 조회 — 로컬 우선, 미스면 Firestore 폴백 (서버 fix되면 활용).
  Future<FaceReading?> fetchCached() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('로그인이 필요합니다');
    }

    final local = await _readLocalCache(user.uid);
    if (local != null) {
      debugPrint('[face] local cache hit');
      return local;
    }

    try {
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
      final reading = FaceReading(category: category, description: description);
      // 서버에서 가져온 결과도 로컬에 미러링.
      await _writeLocalCache(user.uid, reading);
      return reading;
    } catch (e) {
      debugPrint('[face] firestore cache read failed: $e');
      return null;
    }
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
      debugPrint('[face] fn ok');
      final data = Map<String, dynamic>.from(result.data as Map);
      final reading = FaceReading.fromJson(data);
      await _writeLocalCache(uid, reading);
      return reading;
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

  /// 로컬 관상 캐시 삭제 (현재 uid 기준). 프로필 리셋 시 사용.
  Future<void> clearLocalCache() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_cachePrefix${user.uid}');
  }

  Future<FaceReading?> _readLocalCache(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_cachePrefix$uid');
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return FaceReading.fromJson(Map<String, dynamic>.from(map));
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeLocalCache(String uid, FaceReading reading) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_cachePrefix$uid', jsonEncode(reading.toJson()));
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
