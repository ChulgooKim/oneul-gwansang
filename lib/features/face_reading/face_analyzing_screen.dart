import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/services/ad_service.dart';
import 'face_reading_controller.dart';
import 'face_reading_service.dart';

/// 분석 진행 화면. 업로드 + Claude Vision 호출 동안 보여주는 로딩 상태.
class FaceAnalyzingScreen extends ConsumerStatefulWidget {
  final File imageFile;
  const FaceAnalyzingScreen({super.key, required this.imageFile});

  @override
  ConsumerState<FaceAnalyzingScreen> createState() =>
      _FaceAnalyzingScreenState();
}

class _FaceAnalyzingScreenState extends ConsumerState<FaceAnalyzingScreen> {
  Object? _error;
  bool _running = true;
  bool _announcing = false;

  @override
  void initState() {
    super.initState();
    // Vision 호출과 광고 로드를 병렬로 — 분석 끝날 즈음엔 광고 준비됨.
    unawaited(ref.read(adServiceProvider).preloadInterstitial());
    _run();
  }

  Future<void> _run() async {
    final ads = ref.read(adServiceProvider);

    // 분석은 백그라운드 — 광고 보는 동안 동시에 진행.
    final analysisFuture = ref
        .read(faceReadingServiceProvider)
        .analyzeFromFile(widget.imageFile);
    // analysisFuture가 광고 보는 중에 throw해도 unhandled로 로깅되지 않도록 listener 부착.
    // 실제 에러는 아래 await 시점에 다시 잡힘.
    analysisFuture.then<void>((_) {}, onError: (_) {});

    // 광고가 준비됐을 때만 안내 멘트 띄움 (없으면 거짓 안내가 되니 스킵).
    if (ads.isInterstitialReady) {
      setState(() => _announcing = true);
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      if (!mounted) return;
      setState(() => _announcing = false);
      await ads.showInterstitial(onComplete: () {});
    }

    try {
      final result = await analysisFuture;
      ref.read(faceReadingResultProvider.notifier).set(result);
      if (!mounted) return;
      context.go('/face-result');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _running = false;
      });
    }
  }

  void _retry() {
    setState(() {
      _error = null;
      _running = true;
    });
    _run();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('관상 분석 중'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: _running
                ? (_announcing ? const _AnnouncingBody() : const _AnalyzingBody())
                : _ErrorBody(
                    error: _error,
                    onRetry: _retry,
                    onCancel: () => context.go('/camera'),
                  ),
          ),
        ),
      ),
    );
  }
}

class _AnnouncingBody extends StatelessWidget {
  const _AnnouncingBody();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.auto_awesome, size: 56, color: Color(0xFFD4AF37)),
        SizedBox(height: 24),
        Text(
          'AI가 관상 보는 동안',
          style: TextStyle(fontSize: 16, color: Colors.white70),
        ),
        SizedBox(height: 6),
        Text(
          '광고 잠깐 보고 갈게요 ✨',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}

class _AnalyzingBody extends StatelessWidget {
  const _AnalyzingBody();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: 64,
          height: 64,
          child: CircularProgressIndicator(strokeWidth: 4),
        ),
        SizedBox(height: 24),
        Text(
          'AI가 관상을 보고 있어요',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 8),
        Text(
          '잠시만 기다려줘 (10~20초)',
          style: TextStyle(color: Colors.white60),
        ),
      ],
    );
  }
}

class _ErrorBody extends StatelessWidget {
  final Object? error;
  final VoidCallback onRetry;
  final VoidCallback onCancel;
  const _ErrorBody({
    required this.error,
    required this.onRetry,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.error_outline, color: Colors.redAccent, size: 56),
        const SizedBox(height: 16),
        const Text(
          '분석에 실패했어요',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          '$error',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white60, fontSize: 12),
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: onRetry,
          child: const Text('다시 시도'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: onCancel,
          child: const Text('사진 다시 고르기'),
        ),
      ],
    );
  }
}

