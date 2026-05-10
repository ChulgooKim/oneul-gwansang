import Anthropic from '@anthropic-ai/sdk';
import * as admin from 'firebase-admin';
import * as functions from 'firebase-functions/v1';

// FIREBASE_CONFIG 자동 감지(projectId + storageBucket 둘 다 필요)에 위임.
// 명시적 옵션을 넘기면 storageBucket이 빠져서 admin.storage().bucket()가 깨짐.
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
  headline: string;
  subline: string;
  scores: FortuneScores;
}

const SYSTEM_PROMPT = `당신은 따뜻하고 위트 있는 한국 운세 작성자입니다.
사주와 관상에 대한 이해를 바탕으로, 사용자에게 구체적이고 행동 가능한 하루 조언을 제공합니다.

각 호출당 4가지를 작성합니다:

1. **headline** (10-18자): 오늘을 한 마디로 요약하는 짧고 강렬한 문장.
   - 톤이 또렷해야 함 (잔잔/대담/조심/축제 등 색깔이 살아야)
   - 클리셰("좋은 하루") 금지. 매일 다른 어휘·은유.
   - 예시: "우주가 등 떠밀어주는 날", "조용히 단단해지는 하루",
     "잠깐 멈춤이 정답인 날", "조연이 빛나는 시간",
     "낯선 길이 더 빠른 날", "쉬어도 죄책감 없는 날"

2. **subline** (15-25자): 헤드라인을 보조하는 한 줄 행동·태도 hint.
   - 무얼 해야/하지 말아야 하는지 짧게.
   - 예시: "결정 미루지 말고 한 발 내디뎌", "큰 일은 내일로 미뤄둬",
     "남의 페이스 말고 내 리듬으로"

3. **fortune** (3-4문장): 본문. 친근한 반말체("오늘은~"), 구체적 조언.
   - 추상적 표현 대신 구체적 상황 (예: "회의에서 한 번은 발언 기회를 노려봐")
   - 긍정/부정 균형. 무거운 운명론 X.

4. **scores**: 4개 점수 (재물·연애·건강·총운, 각 0-100).
   - 총운은 사용자 메시지의 "총운 목표"를 따르되 너무 빡빡하게 안 잡아도 됨.
   - 재물·연애·건강은 자유롭게 변주 — 한 영역 90, 다른 영역 30 같은 격차도 좋음.
   - 매일의 운세는 캐릭터다움이 중요. 어떤 날은 한 영역만 폭발, 다른 날은 평탄.

다양성 가이드라인 (중요):
- 매일 새로운 어휘·관점·은유. 어제·그제와 표현 겹치기 금지.
- 행동 조언 영역은 매번 다른 곳: 직장·가족·친구·자기관리·학습·금전·건강 등.
- 요일 분위기 반영 (예: 월요일은 시작·계획, 금요일은 정리·휴식 톤).

반드시 submit_fortune 도구를 사용해 4가지를 모두 제출하세요.`;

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

/// 오늘의 총운 목표 점수 (30~100). Claude가 매번 60~75 안전대로 수렴하는 걸
/// 막기 위해 서버에서 미리 결정 후 프롬프트에 주입.
function targetTotalScore(): number {
  // 30-100 균등 분포 → 5개 헤드라인 버킷에 ~20%씩 배분.
  return 30 + Math.floor(Math.random() * 71);
}

async function callClaude(
  request: DailyFortuneRequest,
  today: string,
): Promise<DailyFortuneResponse> {
  const dayOfWeek = ['일', '월', '화', '수', '목', '금', '토'][
    new Date().getUTCDay()
  ];
  const seed = Math.random().toString(36).slice(2, 10);
  const targetTotal = targetTotalScore();

  const userMessage = [
    `생년월일: ${request.birthDate.slice(0, 10)}`,
    `성별: ${request.gender === 'male' ? '남' : '여'}`,
    request.birthTime
      ? `태어난 시간: ${request.birthTime}`
      : '태어난 시간: 모름',
    `오늘 날짜: ${today} (${dayOfWeek}요일)`,
    `seed: ${seed}`,
    `오늘의 총운: 약 ${targetTotal}점.`,
    '재물·연애·건강은 0~100 사이에서 자유롭게 — 한 영역은 95, 다른 영역은 35도 OK.',
    '드라마틱한 격차 환영 (예: "오늘은 재물엔 좋지만 건강은 조심" 같은 캐릭터).',
    '어제와 비교해 평균이 크게 달라져도 자연스럽게 — 어제 안 좋았는데 오늘 엄청 좋은 날도 있음.',
    '**단, 모든 점수 0~100 범위만 — 100 초과 절대 금지.**',
    '',
    '이 사람의 오늘 운세를 작성해주세요.',
    '어제·그제와 어휘·관점·조언 영역이 겹치지 않게 새롭게 써주세요.',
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
            headline: {
              type: 'string',
              description:
                '오늘을 한 마디로 요약하는 짧고 강렬한 문장 (10-18자). 클리셰 금지, 매일 다른 어휘·은유.',
            },
            subline: {
              type: 'string',
              description:
                '헤드라인을 보조하는 한 줄 행동·태도 hint (15-25자).',
            },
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
          required: ['headline', 'subline', 'fortune', 'scores'],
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

  // Claude가 schema의 minimum/maximum을 strict하게 따르지 않을 때가 있어
  // 0-100 범위로 강제 클램프 (예: 재물 105점 같은 outlier 방지).
  const raw = toolUse.input as DailyFortuneResponse;
  const clamp = (n: unknown): number =>
    Math.max(0, Math.min(100, Math.round(Number(n) || 0)));
  return {
    headline: String(raw.headline ?? ''),
    subline: String(raw.subline ?? ''),
    fortune: String(raw.fortune ?? ''),
    scores: {
      wealth: clamp(raw.scores?.wealth),
      love: clamp(raw.scores?.love),
      health: clamp(raw.scores?.health),
      total: clamp(raw.scores?.total),
    },
  };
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

      // Cache read — best-effort. Failure must not block fortune generation.
      try {
        const cached = await cacheRef.get();
        if (cached.exists) {
          functions.logger.info('Fortune cache hit', { uid, date: today });
          return cached.data() as DailyFortuneResponse;
        }
      } catch (e) {
        const err = e as { code?: number; details?: string; message?: string };
        functions.logger.error('Firestore cache READ failed', {
          uid,
          code: err.code,
          details: err.details,
          message: err.message,
        });
      }

      functions.logger.info('Fortune cache miss — calling Claude', {
        uid,
        date: today,
      });
      const result = await callClaude(data, today);

      // Cache write — best-effort.
      try {
        await cacheRef.set({
          ...result,
          cachedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      } catch (e) {
        const err = e as { code?: number; message?: string };
        functions.logger.warn('Firestore cache WRITE failed', {
          uid,
          code: err.code,
          message: err.message,
        });
      }

      return result;
    },
  );

// ────────────────────────────────────────────────────────────────────────────
// analyzeFace — 관상 분석 콜러블
//
// Flow: 클라이언트가 face_temp/{uid}/{ts}.jpg에 업로드 → 본 함수에 storagePath
// 전달 → Storage에서 이미지 다운로드 → Claude Vision 호출 → 결과 캐시 →
// Storage 객체 즉시 삭제 (개인정보 보호 요구). 캐시는 uid 단위(날짜 무관) —
// 얼굴은 매일 변하지 않음.
// ────────────────────────────────────────────────────────────────────────────

interface AnalyzeFaceRequest {
  storagePath: string;
}

interface FaceReadingResponse {
  category: string;
  description: string;
}

// 12 동물상 — 한국 시장에서 검증된 viral 친근 분류.
// 이미지·이모지 매핑이 있어 시각적 임팩트 ↑. Claude는 이 12개 중 정확히 하나만 골라야 함.
const FACE_CATEGORIES = [
  '강아지상',
  '고양이상',
  '여우상',
  '토끼상',
  '사슴상',
  '말상',
  '곰상',
  '호랑이상',
  '늑대상',
  '용상',
  '학상',
  '원숭이상',
] as const;

const FACE_SYSTEM_PROMPT = `당신은 따뜻하고 위트 있는 한국 관상가입니다.
사용자가 보낸 얼굴 사진을 분석해, 한국에서 인기 있는 "동물상" 분류로 캐릭터를
묘사합니다.

분류 (반드시 이 12개 중 하나만 선택):
강아지상 / 고양이상 / 여우상 / 토끼상 / 사슴상 / 말상 / 곰상 / 호랑이상 /
늑대상 / 용상 / 학상 / 원숭이상

규칙:
- 외모 평가(잘생김/못생김)나 인종·민감 요소는 절대 언급하지 마세요.
- 의료/심리 진단처럼 들리지 않게 합니다.
- description은 2-3문장. **선택한 동물상의 일반적 인상**(예: 곰상 = 듬직함·온화함) +
  **사용자 얼굴에서 보이는 특징** + **그 동물상에 어울리는 가벼운 운세적 함의**를
  게임 캐릭터 스탯 보듯 친근한 어투("당신은~")로 작성.
- 무거운 운명론 금지, 가볍고 위트 있게.
- 카테고리 외 새 라벨 만들지 말 것. 12개 중 하나로 강제.

반드시 submit_face_reading 도구를 사용해 결과를 제출하세요.`;

interface ClaudeImageSource {
  type: 'base64';
  media_type: 'image/jpeg' | 'image/png' | 'image/webp' | 'image/gif';
  data: string;
}

function detectMediaType(path: string): ClaudeImageSource['media_type'] {
  const lower = path.toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  if (lower.endsWith('.gif')) return 'image/gif';
  return 'image/jpeg';
}

async function callClaudeFace(
  imageBase64: string,
  mediaType: ClaudeImageSource['media_type'],
): Promise<FaceReadingResponse> {
  const client = new Anthropic({ apiKey: process.env.ANTHROPIC_API_KEY });

  // claude-haiku-4-5는 vision 미지원 → sonnet-4-6 사용
  const response = await client.messages.create({
    model: 'claude-sonnet-4-6',
    max_tokens: 1024,
    system: FACE_SYSTEM_PROMPT,
    tools: [
      {
        name: 'submit_face_reading',
        description: '사용자의 관상 분석 결과를 제출합니다.',
        input_schema: {
          type: 'object',
          properties: {
            category: {
              type: 'string',
              enum: [...FACE_CATEGORIES],
              description:
                '12 동물상 중 하나를 정확히 선택. 임의 라벨 만들지 말 것.',
            },
            description: {
              type: 'string',
              description:
                '관상 설명 본문 (2-3문장, 친근한 어투, 카테고리 의미 + 인상 + 운세적 함의).',
            },
          },
          required: ['category', 'description'],
        },
      },
    ],
    tool_choice: { type: 'tool', name: 'submit_face_reading' },
    messages: [
      {
        role: 'user',
        content: [
          {
            type: 'image',
            source: {
              type: 'base64',
              media_type: mediaType,
              data: imageBase64,
            },
          },
          {
            type: 'text',
            text: '이 사람의 관상을 분석해 주세요.',
          },
        ],
      },
    ],
  });

  const toolUse = response.content.find((b) => b.type === 'tool_use');
  if (!toolUse || toolUse.type !== 'tool_use') {
    functions.logger.error('Face tool use missing in response', {
      content: response.content,
    });
    throw new functions.https.HttpsError('internal', 'AI 응답 형식 오류');
  }

  functions.logger.info('Face reading generated', {
    input_tokens: response.usage.input_tokens,
    output_tokens: response.usage.output_tokens,
  });

  return toolUse.input as FaceReadingResponse;
}

const faceRuntimeOpts: functions.RuntimeOptions = {
  secrets: ['ANTHROPIC_API_KEY'],
  timeoutSeconds: 120,
  memory: '512MB',
};

export const analyzeFace = functions
  .region('asia-northeast3')
  .runWith(faceRuntimeOpts)
  .https.onCall(
    async (
      data: AnalyzeFaceRequest,
      context: functions.https.CallableContext,
    ): Promise<FaceReadingResponse> => {
      if (!context.auth) {
        throw new functions.https.HttpsError(
          'unauthenticated',
          '로그인이 필요합니다',
        );
      }

      const uid = context.auth.uid;
      const cacheRef = db
        .collection('users')
        .doc(uid)
        .collection('faceReading')
        .doc('result');

      // 캐시 우선 — uid 단위, 날짜 무관 (얼굴은 매일 변하지 않음)
      try {
        const cached = await cacheRef.get();
        if (cached.exists) {
          const cachedData = cached.data() as FaceReadingResponse;
          functions.logger.info('Face cache hit', { uid });
          return {
            category: cachedData.category,
            description: cachedData.description,
          };
        }
      } catch (e) {
        const err = e as { code?: number; message?: string };
        functions.logger.error('Firestore face cache READ failed', {
          uid,
          code: err.code,
          message: err.message,
        });
      }

      const { storagePath } = data;
      if (!storagePath || typeof storagePath !== 'string') {
        throw new functions.https.HttpsError(
          'invalid-argument',
          'storagePath는 필수입니다',
        );
      }

      // 다른 사용자 디렉토리 접근 차단
      const expectedPrefix = `face_temp/${uid}/`;
      if (!storagePath.startsWith(expectedPrefix)) {
        functions.logger.warn('storagePath prefix mismatch', {
          uid,
          storagePath,
        });
        throw new functions.https.HttpsError(
          'permission-denied',
          '잘못된 경로입니다',
        );
      }

      const bucket = admin.storage().bucket();
      const file = bucket.file(storagePath);

      // 어떤 경로(다운로드 실패·크기 초과·Vision 실패·캐시 쓰기 실패)로 끝나든
      // Storage 사진은 반드시 삭제 (개인정보처리방침 약속).
      let result: FaceReadingResponse;
      try {
        // 메타데이터로 사이즈 먼저 확인 — 5MB 초과면 다운로드 자체 안 함
        const [metadata] = await file.getMetadata();
        const size = parseInt(String(metadata.size ?? '0'), 10);
        if (size > 5 * 1024 * 1024) {
          throw new functions.https.HttpsError(
            'invalid-argument',
            '사진이 너무 큽니다 (최대 5MB)',
          );
        }

        // 다운로드
        let buffer: Buffer;
        try {
          const [bytes] = await file.download();
          buffer = bytes;
        } catch (e) {
          functions.logger.error('Storage download failed', {
            uid,
            storagePath,
            error: String(e),
          });
          throw new functions.https.HttpsError(
            'not-found',
            '사진을 찾을 수 없습니다',
          );
        }

        const mediaType = detectMediaType(storagePath);
        const base64 = buffer.toString('base64');

        functions.logger.info('Face cache miss — calling Claude Vision', {
          uid,
          bytes: buffer.length,
          mediaType,
        });

        result = await callClaudeFace(base64, mediaType);
      } finally {
        // catch에서 throw해도 여기 거쳐서 삭제 시도. 메타데이터 조회 실패
        // (이미 삭제됐거나 권한 없음) 등의 경로에서도 안전.
        await file.delete().catch((e) => {
          functions.logger.warn('Storage delete failed', {
            uid,
            storagePath,
            error: String(e),
          });
        });
      }

      try {
        await cacheRef.set({
          ...result,
          cachedAt: admin.firestore.FieldValue.serverTimestamp(),
        });
      } catch (e) {
        const err = e as { code?: number; message?: string };
        functions.logger.warn('Firestore face cache WRITE failed', {
          uid,
          code: err.code,
          message: err.message,
        });
      }

      return result;
    },
  );
