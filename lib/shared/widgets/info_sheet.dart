import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const _privacyUrl =
    'https://chulgookim.github.io/oneul-gwansang/privacy.html';
const _termsUrl = 'https://chulgookim.github.io/oneul-gwansang/terms.html';
const _contactEmail = 'kcgkyg@gmail.com';

/// 홈 화면 정보·정책 바텀 시트.
/// AppBar의 정보 아이콘을 탭했을 때 노출.
Future<void> showInfoSheet(
  BuildContext context, {
  required VoidCallback onResetProfile,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF1A1424),
    isScrollControlled: false,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _InfoSheet(onResetProfile: onResetProfile),
  );
}

class _InfoSheet extends StatelessWidget {
  final VoidCallback onResetProfile;
  const _InfoSheet({required this.onResetProfile});

  Future<void> _open(String url) async {
    final uri = Uri.parse(url);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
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
