import 'package:flutter/material.dart';

/// 결과 화면 공통 공유 버튼. 골드 그라데이션 + 글로우.
/// Daily fortune 결과(result_screen)와 관상 결과(face_result_screen)가 모두 사용.
class FortuneShareButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool busy;
  const FortuneShareButton({
    super.key,
    required this.onPressed,
    required this.busy,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: const LinearGradient(
          colors: [Color(0xFFD4AF37), Color(0xFFF1D77A)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD4AF37).withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (busy)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(Color(0xFF0F0B1A)),
                    ),
                  )
                else
                  const Icon(Icons.ios_share,
                      size: 18, color: Color(0xFF0F0B1A)),
                const SizedBox(width: 10),
                Text(
                  busy ? '이미지 만드는 중...' : '공유하기',
                  style: const TextStyle(
                    color: Color(0xFF0F0B1A),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
