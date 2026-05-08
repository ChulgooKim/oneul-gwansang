import { onCall, HttpsError } from 'firebase-functions/v2/https';
import { logger } from 'firebase-functions/v2';

interface DailyFortuneRequest {
  birthDate: string;
  gender: 'male' | 'female';
  birthTime?: string;
}

interface FortuneScores {
  wealth: number;
  love: number;
  health: number;
  total: number;
}

interface DailyFortuneResponse {
  fortune: string;
  scores: FortuneScores;
}

/**
 * 일일 운세 생성. Claude API 호출은 Phase 2에서 추가.
 * 현재는 plumbing 검증용 더미 응답.
 *
 * Region: asia-northeast3 (서울) — 한국 사용자 latency 최적화.
 */
export const generateDailyFortune = onCall<
  DailyFortuneRequest,
  Promise<DailyFortuneResponse>
>(
  { region: 'asia-northeast3' },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError('unauthenticated', '로그인이 필요합니다');
    }

    const { birthDate, gender } = request.data;
    if (!birthDate || !gender) {
      throw new HttpsError(
        'invalid-argument',
        'birthDate와 gender는 필수입니다',
      );
    }

    logger.info('Generating fortune', {
      uid: request.auth.uid,
      birthDate,
      gender,
    });

    // TODO(claude): Anthropic API 호출 + 캐싱 (Firestore: ${uid}_${YYYY-MM-DD})
    return {
      fortune: '오늘은 새로운 시작에 좋은 날입니다. 작은 결정이 큰 변화를 만들어낼 거예요.',
      scores: { wealth: 75, love: 80, health: 70, total: 75 },
    };
  },
);
