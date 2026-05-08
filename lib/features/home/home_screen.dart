import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('오늘의 운세')),
      body: Center(
        child: FilledButton(
          onPressed: () => context.go('/camera'),
          child: const Text('관상 보기'),
        ),
      ),
    );
  }
}
