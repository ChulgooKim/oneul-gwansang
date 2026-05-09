import Anthropic from '@anthropic-ai/sdk';
import * as admin from 'firebase-admin';
import * as functions from 'firebase-functions/v1';

admin.initializeApp();
const db = admin.firestore();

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

const SYSTEM_PROMPT = `당신은 따뜻하고 위트 있는 한국 운세 작성자입니다.
사주와 관상에 대한 이해를 바탕으로, 사용자에게 구체적이고 행동 가능한 하루 조언을 제공합니다.

톤 가이드라인:
- 무거운 운명론 X, 게임 캐릭터 능력치 보듯 가볍고 친근하게
- "오늘은~"으로 시작하는 친근한 반말
- 추상적 표현 대신 구체적 조언 (예: "회의에서 한 번은 발언 기회를 노려봐")
- 긍정/부정의 균형 (모든 점수가 80+이면 부자연스러움. 한두 영역은 50-70 사이)
- 3-4문장 분량

반드시 submit_fortune 도구를 사용해 결과를 제출하세요.`;

const runtimeOpts: functions.RuntimeOptions = {
  secrets: ['ANTHROPIC_API_KEY'],
  timeoutSeconds: 60,
  memory: '256MB',
};

/** YYYY-MM-DD in Asia/Seoul (KST). 날짜 경계가 한국 자정 기준이 되도록. */
function todayInKorea(): string {
  return new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Seoul',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).format(new Date());
}

async function callClaude(
  request: DailyFortuneRequest,
  today: string,
): Promise<DailyFortuneResponse> {
  const userMessage = [
    `생년월일: ${request.birthDate.slice(0, 10)}`,
    `성별: ${request.gender === 'male' ? '남' : '여'}`,
    request.birthTime
      ? `태어난 시간: ${request.birthTime}`
      : '태어난 시간: 모름',
    `오늘 날짜: ${today}`,
    '',
    '이 사람의 오늘 운세를 작성해주세요.',
  ].join('\n');

  const client = new Anthropic({ apiKey: process.env.ANTHROPIC_API_KEY });

  const response = await client.messages.create({
    model: 'claude-haiku-4-5',
    max_tokens: 1024,
    system: SYSTEM_PROMPT,
    tools: [
      {
        name: 'submit_fortune',
        description: '사용자에게 보여줄 오늘의 운세를 제출합니다.',
        input_schema: {
          type: 'object',
          properties: {
            fortune: {
              type: 'string',
              description: '오늘의 운세 본문 (3-4문장, 친근한 반말체)',
            },
            scores: {
              type: 'object',
              properties: {
                wealth: {
                  type: 'integer',
                  description: '재물운 0-100',
                  minimum: 0,
                  maximum: 100,
                },
                love: {
                  type: 'integer',
                  description: '연애/대인운 0-100',
                  minimum: 0,
                  maximum: 100,
                },
                health: {
                  type: 'integer',
                  description: '건강운 0-100',
                  minimum: 0,
                  maximum: 100,
                },
                total: {
                  type: 'integer',
                  description: '총운 0-100',
                  minimum: 0,
                  maximum: 100,
                },
              },
              required: ['wealth', 'love', 'health', 'total'],
            },
          },
          required: ['fortune', 'scores'],
        },
      },
    ],
    tool_choice: { type: 'tool', name: 'submit_fortune' },
    messages: [{ role: 'user', content: userMessage }],
  });

  const toolUse = response.content.find((b) => b.type === 'tool_use');
  if (!toolUse || toolUse.type !== 'tool_use') {
    functions.logger.error('Tool use missing in response', {
      content: response.content,
    });
    throw new functions.https.HttpsError('internal', 'AI 응답 형식 오류');
  }

  functions.logger.info('Fortune generated', {
    input_tokens: response.usage.input_tokens,
    output_tokens: response.usage.output_tokens,
  });

  return toolUse.input as DailyFortuneResponse;
}

export const dailyFortune = functions
  .region('asia-northeast3')
  .runWith(runtimeOpts)
  .https.onCall(
    async (
      data: DailyFortuneRequest,
      context: functions.https.CallableContext,
    ): Promise<DailyFortuneResponse> => {
      if (!context.auth) {
        throw new functions.https.HttpsError(
          'unauthenticated',
          '로그인이 필요합니다',
        );
      }

      const { birthDate, gender } = data;
      if (!birthDate || !gender) {
        throw new functions.https.HttpsError(
          'invalid-argument',
          'birthDate와 gender는 필수입니다',
        );
      }

      const uid = context.auth.uid;
      const today = todayInKorea();
      const cacheRef = db
        .collection('users')
        .doc(uid)
        .collection('dailyFortune')
        .doc(today);

      const cached = await cacheRef.get();
      if (cached.exists) {
        const cachedData = cached.data() as DailyFortuneResponse;
        functions.logger.info('Fortune cache hit', { uid, date: today });
        return cachedData;
      }

      functions.logger.info('Fortune cache miss — calling Claude', {
        uid,
        date: today,
      });
      const result = await callClaude(data, today);

      await cacheRef.set({
        ...result,
        cachedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      return result;
    },
  );
