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

  /// 스크린샷용 dev 오버라이드 — 임의의 카테고리로 캐시 덮어쓰기.
  /// description은 카테고리별 stub. resolvedFaceReadingProvider invalidate
  /// 후 재진입하면 새 카테고리로 화면 갱신.
  Future<void> overrideCategoryForScreenshot(String category) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final reading = FaceReading(
      category: category,
      description: _stubDescription[category] ?? '관상 설명 미리보기.',
    );
    await _writeLocalCache(user.uid, reading);
  }

  static const Map<String, String> _stubDescription = {
    '강아지상':
        '당신은 사람을 잘 따르고 친근한 분위기를 풍기는 강아지상이에요. 처음 만난 사람도 금세 마음을 열게 만드는 따뜻한 매력이 있죠. 무리 안에서 분위기를 부드럽게 만드는 핵심 역할.',
    '고양이상':
        '당신은 도도하면서도 신비로운 고양이상이에요. 거리를 두는 듯하지만 한 번 마음을 열면 깊은 정을 나누는 타입이죠. 자신만의 페이스가 분명한 독립적인 매력.',
    '여우상':
        '당신은 영리하고 분위기를 빠르게 읽어내는 여우상이에요. 눈빛에 재치가 살아있어 대화의 흐름을 자기 쪽으로 끌어오는 능력이 있죠. 한 발 앞서 생각하는 타입.',
    '토끼상':
        '당신은 순하고 사랑스러운 인상의 토끼상이에요. 큰 눈에서 풍기는 호기심과 따뜻함이 주변을 환하게 만들죠. 보호본능을 자극하는 다정한 캐릭터.',
    '사슴상':
        '당신은 우아하고 차분한 분위기의 사슴상이에요. 또렷한 이목구비와 단정한 분위기가 신뢰감을 주죠. 조용하지만 자기 자리를 단단히 지키는 타입.',
    '말상':
        '당신은 시원시원하고 에너지가 넘치는 말상이에요. 또렷한 윤곽과 자신감 있는 표정이 리더십을 보여주죠. 한번 마음먹은 일은 끝까지 밀어붙이는 추진력.',
    '곰상':
        '당신은 듬직하고 포근한 분위기의 곰상이에요. 무던해 보이지만 속이 깊고 한 번 정 주면 끝까지 챙기는 타입이죠. 옆에 있는 사람을 안정시키는 존재감.',
    '호랑이상':
        '당신은 강렬한 인상의 호랑이상이에요. 또렷한 눈매와 카리스마 있는 분위기로 어딜 가도 시선을 끄는 타입이죠. 결단력과 추진력이 강점.',
    '늑대상':
        '당신은 시크하고 날카로운 분위기의 늑대상이에요. 거리감이 있어 보이지만 친해지면 한결같은 의리파. 자신만의 영역을 분명하게 지키는 타입.',
    '용상':
        '당신은 기품 있고 비범한 아우라의 용상이에요. 평범해 보이지 않는 분위기로 자연스럽게 사람을 모으는 타입이죠. 큰 그림을 보는 시야가 강점.',
    '학상':
        '당신은 단아하고 우아한 분위기의 학상이에요. 차분한 표정 속에 깊은 사색이 묻어나는 타입. 한 발 떨어져 사물을 바라보는 통찰력이 매력이죠.',
    '원숭이상':
        '당신은 재치 넘치고 변화에 빠른 원숭이상이에요. 표정이 풍부하고 대화 센스가 좋아 분위기를 살리는 타입이죠. 호기심이 강해 다양한 영역에서 두각.',
  };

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
