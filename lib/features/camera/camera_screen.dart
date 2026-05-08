import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class CameraScreen extends StatelessWidget {
  const CameraScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('얼굴 사진')),
      body: Center(
        child: FilledButton(
          onPressed: () => context.go('/result'),
          child: const Text('분석하기'),
        ),
      ),
    );
  }
}
