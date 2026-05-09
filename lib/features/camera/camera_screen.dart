import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../face_reading/face_reading_service.dart';

/// 관상용 얼굴 사진 캡처 화면.
///
/// - 캐시된 결과가 있으면 즉시 결과 화면으로 보냄 (사진 다시 요구 X)
/// - 사진은 카메라 또는 갤러리에서 선택
/// - 선택 후 미리보기 → 분석 시작
class CameraScreen extends ConsumerStatefulWidget {
  const CameraScreen({super.key});

  @override
  ConsumerState<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends ConsumerState<CameraScreen> {
  final ImagePicker _picker = ImagePicker();
  File? _pickedImage;
  bool _checkingCache = true;
  String? _pickError;

  @override
  void initState() {
    super.initState();
    _checkCache();
  }

  Future<void> _checkCache() async {
    try {
      final cached = await ref.read(faceReadingServiceProvider).fetchCached();
      if (!mounted) return;
      if (cached != null) {
        // 이미 분석된 사용자 — 바로 결과로
        context.go('/face-result');
        return;
      }
    } catch (_) {
      // 캐시 조회 실패는 무시 — 사용자가 사진 찍어서 진행하면 됨
    }
    if (!mounted) return;
    setState(() => _checkingCache = false);
  }

  Future<void> _pick(ImageSource source) async {
    setState(() => _pickError = null);
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1024,
        maxHeight: 1024,
        preferredCameraDevice: CameraDevice.front,
      );
      if (picked == null) return;
      if (!mounted) return;
      setState(() => _pickedImage = File(picked.path));
    } catch (e) {
      if (!mounted) return;
      setState(() => _pickError = '사진을 가져올 수 없어요: $e');
    }
  }

  void _startAnalysis() {
    final file = _pickedImage;
    if (file == null) return;
    context.go('/face-analyzing', extra: file);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('관상 보기'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.go('/home'),
        ),
      ),
      body: _checkingCache
          ? const _CacheCheckLoading()
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _Guide(),
                    const SizedBox(height: 16),
                    Expanded(
                      child: _PreviewPane(file: _pickedImage),
                    ),
                    if (_pickError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _pickError!,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _pick(ImageSource.camera),
                            icon: const Icon(Icons.camera_alt_outlined),
                            label: const Text('카메라'),
                            style: OutlinedButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _pick(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library_outlined),
                            label: const Text('갤러리'),
                            style: OutlinedButton.styleFrom(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _pickedImage == null ? null : _startAnalysis,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: const Text('분석 시작'),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _CacheCheckLoading extends StatelessWidget {
  const _CacheCheckLoading();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('이전 분석 결과를 확인 중...'),
        ],
      ),
    );
  }
}

class _Guide extends StatelessWidget {
  const _Guide();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text(
              '얼굴이 잘 보이는 사진을 골라줘',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 6),
            Text(
              '· 정면 · 밝은 조명 · 마스크/모자 X\n· 사진은 분석 직후 즉시 삭제돼요',
              style: TextStyle(fontSize: 12, color: Colors.white70, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewPane extends StatelessWidget {
  final File? file;
  const _PreviewPane({required this.file});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1A1424),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white24),
      ),
      clipBehavior: Clip.antiAlias,
      child: file == null
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.face_outlined, size: 64, color: Colors.white24),
                  SizedBox(height: 12),
                  Text(
                    '아래 버튼으로 사진을 골라줘',
                    style: TextStyle(color: Colors.white54),
                  ),
                ],
              ),
            )
          : AspectRatio(
              aspectRatio: 1,
              child: Image.file(file!, fit: BoxFit.cover),
            ),
    );
  }
}
