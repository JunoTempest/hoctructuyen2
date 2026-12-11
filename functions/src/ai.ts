// functions/src/ai.ts
//
// Proxy gọi Gemini: API key chỉ nằm trên server (Secret Manager),
// app gửi Firebase ID token để xác thực người dùng.
//
// POST https://us-central1-<project>.cloudfunctions.net/aiChat
//   Header: Authorization: Bearer <Firebase ID token>
//   Body:   { contents, system_instruction?, generationConfig?, stream? }
//   stream = true  → trả về SSE y như Gemini streamGenerateContent?alt=sse
//   stream = false → trả về JSON y như Gemini generateContent

import * as admin from 'firebase-admin';
import { logger } from 'firebase-functions';
import { defineSecret } from 'firebase-functions/params';
import { onRequest } from 'firebase-functions/v2/https';

if (!admin.apps.length) admin.initializeApp();

const GEMINI_API_KEY = defineSecret('GEMINI_API_KEY');
const GEMINI_MODEL   = 'gemini-3-flash-preview';
const GEMINI_BASE    = 'https://generativelanguage.googleapis.com/v1beta/models';

export const aiChat = onRequest(
  {
    secrets:        [GEMINI_API_KEY],
    cors:           true,
    timeoutSeconds: 300,
    memory:         '512MiB',
  },
  async (req, res) => {
    if (req.method !== 'POST') {
      res.status(405).json({ error: 'Method not allowed' });
      return;
    }

    // ── Xác thực người dùng ──────────────────────────────────
    const match = (req.get('Authorization') || '').match(/^Bearer (.+)$/);
    if (!match) {
      res.status(401).json({ error: 'Bạn cần đăng nhập để dùng trợ lý AI' });
      return;
    }
    let uid: string;
    try {
      uid = (await admin.auth().verifyIdToken(match[1])).uid;
    } catch {
      res.status(401).json({ error: 'Phiên đăng nhập không hợp lệ, hãy đăng nhập lại' });
      return;
    }

    // ── Chỉ chuyển tiếp các trường cần thiết ─────────────────
    const body = (req.body || {}) as Record<string, unknown>;
    if (!Array.isArray(body['contents']) || body['contents'].length === 0) {
      res.status(400).json({ error: 'Thiếu nội dung tin nhắn' });
      return;
    }
    const payload: Record<string, unknown> = { contents: body['contents'] };
    if (body['system_instruction']) payload['system_instruction'] = body['system_instruction'];
    if (body['generationConfig'])   payload['generationConfig']   = body['generationConfig'];

    const stream = body['stream'] === true;
    const url = stream
      ? `${GEMINI_BASE}/${GEMINI_MODEL}:streamGenerateContent?alt=sse`
      : `${GEMINI_BASE}/${GEMINI_MODEL}:generateContent`;

    try {
      const upstream = await fetch(url, {
        method:  'POST',
        headers: {
          'Content-Type':   'application/json',
          'x-goog-api-key': GEMINI_API_KEY.value(),
        },
        body: JSON.stringify(payload),
      });

      if (!upstream.ok || !stream || !upstream.body) {
        const text = await upstream.text();
        if (!upstream.ok) logger.warn(`[aiChat] Gemini ${upstream.status} uid=${uid}: ${text.slice(0, 500)}`);
        res.status(upstream.status).type('application/json').send(text);
        return;
      }

      // ── Stream SSE về app ───────────────────────────────────
      res.status(200);
      res.setHeader('Content-Type', 'text/event-stream; charset=utf-8');
      res.setHeader('Cache-Control', 'no-cache');
      res.flushHeaders();

      const reader = upstream.body.getReader();
      res.on('close', () => {
        if (!res.writableEnded) reader.cancel().catch(() => undefined);
      });

      for (;;) {
        const { done, value } = await reader.read();
        if (done) break;
        res.write(Buffer.from(value));
      }
      res.end();
    } catch (err) {
      logger.error('[aiChat] Error:', err);
      if (!res.headersSent) {
        res.status(502).json({ error: 'Không kết nối được tới Gemini' });
      } else {
        res.end();
      }
    }
  },
);
