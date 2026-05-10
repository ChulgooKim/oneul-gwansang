import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'app.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // App Check — Cloud Functions/Firestore/Storage 호출이 실제 우리 앱에서
  // 왔는지 검증 (스크립트 공격으로부터 Anthropic 비용 보호).
  //
  // - debug 빌드: AndroidProvider.debug → 첫 실행 시 logcat에 debug token 출력.
  //   Firebase Console → App Check → Apps → 앱 선택 → Manage debug tokens
  //   에서 등록해야 함.
  // - release 빌드: AndroidProvider.playIntegrity → Play Store 등록된 앱에서 자동 동작.
  //
  // Firebase Console의 enforcement 토글은 Play Store 출시 후 ON.
  // 그 전엔 토큰 attach만 시도 (실패해도 함수는 통과).
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? AndroidDebugProvider()
          : AndroidPlayIntegrityProvider(),
    );
  } catch (e, st) {
    debugPrint('App Check activate failed: $e\n$st');
  }

  if (FirebaseAuth.instance.currentUser == null) {
    try {
      await FirebaseAuth.instance.signInAnonymously();
    } catch (e, st) {
      debugPrint('Anonymous auth failed: $e\n$st');
    }
  }

  await MobileAds.instance.initialize();

  runApp(const ProviderScope(child: FortuneApp()));
}
