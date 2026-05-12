import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../features/face_reading/face_reading_controller.dart';
import '../../features/face_reading/face_reading_service.dart';

const _privacyUrl =
    'https://chulgookim.github.io/oneul-gwansang/privacy.html';
const _termsUrl = 'https://chulgookim.github.io/oneul-gwansang/terms.html';
const _contactEmail = 'kcgkyg@gmail.com';

const List<String> _categories = [
  '강아지상', '고양이상', '여우상', '토끼상',
  '사슴상', '말상', '곰상', '호랑이상',
  '늑대상', '용상', '학상', '원숭이상',
];

/// 홈 화면 정보·정책 바텀 시트.
/// AppBar의 정보 아이콘을 탭했을 때 노출.
Future<void> showInfoSheet(
  BuildContext context, {
  required VoidCallback onResetProfile,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF1A1424),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _InfoSheet(onResetProfile: onResetProfile),
  );
}

class _InfoSheet extends ConsumerWidget {
  final VoidCallback onResetProfile;
  const _InfoSheet({required this.onResetProfile});

  Future<void> _open(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _showCategoryPicker(BuildContext ctx, WidgetRef ref) async {
    final picked = await showDialog<String>(
      context: ctx,
      builder: (dctx) => SimpleDialog(
        backgroundColor: const Color(0xFF1A1424),
        title: const Text(
          '관상 강제 카테고리',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
        children: _categories
            .map((cat) => SimpleDialogOption(
                  onPressed: () => Navigator.of(dctx).pop(cat),
                  child: Text(cat, style: const TextStyle(color: Colors.white)),
                ))
            .toList(),
      ),
    );
    if (picked == null) return;
    await ref
        .read(faceReadingServiceProvider)
        .overrideCategoryForScreenshot(picked);
    ref.read(faceReadingResultProvider.notifier).clear();
    ref.invalidate(resolvedFaceReadingProvider);
    if (ctx.mounted) {
      Navigator.of(ctx).pop();
      ScaffoldMessenger.of(ctx).showSnackBar(
        SnackBar(content: Text('$picked 으로 변경됨. 관상 보기 다시 진입하면 적용됨.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              '오늘의 관상',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'AI 관상 + 매일 운세',
              style: TextStyle(fontSize: 13, color: Colors.white60),
            ),
            const SizedBox(height: 18),
            _InfoTile(
              icon: Icons.shield_outlined,
              label: '개인정보처리방침',
              onTap: () => _open(_privacyUrl),
            ),
            _InfoTile(
              icon: Icons.description_outlined,
              label: '이용약관',
              onTap: () => _open(_termsUrl),
            ),
            _InfoTile(
              icon: Icons.mail_outline,
              label: '문의 — $_contactEmail',
              onTap: () => _open('mailto:$_contactEmail'),
            ),
            const SizedBox(height: 8),
            const Divider(color: Colors.white12, height: 1),
            const SizedBox(height: 8),
            _InfoTile(
              icon: Icons.refresh,
              label: '정보 다시 입력 (개발용)',
              danger: true,
              onTap: () {
                Navigator.of(context).pop();
                onResetProfile();
              },
            ),
            // debug 빌드에만 노출 — 스크린샷 캡처용 카테고리 강제 변경 도구.
            if (kDebugMode)
              _InfoTile(
                icon: Icons.science_outlined,
                label: '관상 강제 카테고리 (debug)',
                danger: true,
                onTap: () => _showCategoryPicker(context, ref),
              ),
          ],
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  const _InfoTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = danger ? Colors.redAccent : Colors.white;
    return ListTile(
      leading: Icon(icon, color: color, size: 20),
      title: Text(label, style: TextStyle(color: color, fontSize: 14)),
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      dense: true,
    );
  }
}
