import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/camera/camera_screen.dart';
import '../../features/face_reading/face_analyzing_screen.dart';
import '../../features/face_reading/face_result_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/result/result_screen.dart';
import '../../features/splash/splash_screen.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, __) => const SplashScreen()),
      GoRoute(
          path: '/onboarding',
          builder: (_, __) => const OnboardingScreen()),
      GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
      GoRoute(path: '/camera', builder: (_, __) => const CameraScreen()),
      GoRoute(
        path: '/face-analyzing',
        builder: (_, state) {
          final file = state.extra;
          if (file is! File) {
            // 잘못된 진입 — 카메라로 되돌림
            return const CameraScreen();
          }
          return FaceAnalyzingScreen(imageFile: file);
        },
      ),
      GoRoute(
        path: '/face-result',
        builder: (_, __) => const FaceResultScreen(),
      ),
      GoRoute(path: '/result', builder: (_, __) => const ResultScreen()),
    ],
  );
});
