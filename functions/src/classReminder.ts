// functions/src/classReminder.ts
//
// Cloud Function chạy mỗi 15 phút, tìm các session bắt đầu trong 30-45 phút tới
// → gửi FCM push thật về máy + ghi Firestore (để hiện trong app)

import * as admin from 'firebase-admin';
import { onSchedule } from 'firebase-functions/v2/scheduler';
import { logger } from 'firebase-functions';

if (!admin.apps.length) admin.initializeApp();

const db = admin.firestore();

const REMINDER_WINDOW_START_MIN = 30;
const REMINDER_WINDOW_END_MIN   = 45;

// ── Lấy FCM token của user ────────────────────────────────────
async function getFcmToken(userId: string): Promise<string | null> {
  const snap = await db.collection('users').doc(userId).get();
  return (snap.data()?.['fcmToken'] as string) ?? null;
}

// ── Gửi FCM push + ghi Firestore ─────────────────────────────
async function sendReminder(opts: {
  userId:      string;
  sessionId:   string;
  title:       string;
  body:        string;
}): Promise<void> {
  const { userId, sessionId, title, body } = opts;

  // Ghi Firestore (hiện trong app khi đang mở)
  await db.collection('notifications').add({
    userId,
    sessionId,
    type:      'classReminder',
    title,
    body,
    read:      false,
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  // Gửi FCM push (push về máy khi app tắt/nền)
  const token = await getFcmToken(userId);
  if (!token) {
    logger.info(`[classReminder] No FCM token for user=${userId}, skipping push.`);
    return;
  }

  try {
    await admin.messaging().send({
      token,
      notification: { title, body },
      android: {
        notification: {
          channelId: 'edu_app_high',   // khớp với channel trong fcm_service.dart
          priority:  'high',
          sound:     'default',
        },
        priority: 'high',
      },
      apns: {
        payload: {
          aps: {
            sound: 'default',
            badge: 1,
          },
        },
      },
    });
    logger.info(`[classReminder] ✅ FCM sent to user=${userId}`);
  } catch (err: any) {
    // Token hết hạn / invalid → xoá khỏi Firestore
    if (
      err.code === 'messaging/registration-token-not-registered' ||
      err.code === 'messaging/invalid-registration-token'
    ) {
      await db.collection('users').doc(userId).update({ fcmToken: admin.firestore.FieldValue.delete() });
      logger.warn(`[classReminder] Invalid token for user=${userId}, removed.`);
    } else {
      logger.error(`[classReminder] FCM error for user=${userId}:`, err);
    }
  }
}

function formatTime(date: Date): string {
  const h  = String(date.getHours()).padStart(2, '0');
  const m  = String(date.getMinutes()).padStart(2, '0');
  const d  = String(date.getDate()).padStart(2, '0');
  const mo = String(date.getMonth() + 1).padStart(2, '0');
  return `${h}:${m} ngày ${d}/${mo}`;
}

// ── Cloud Function ────────────────────────────────────────────
export const classReminder = onSchedule(
  {
    schedule:        'every 15 minutes',
    timeZone:        'Asia/Ho_Chi_Minh',
    retryCount:      1,
    maxRetrySeconds: 60,
  },
  async () => {
    const now         = new Date();
    const windowStart = new Date(now.getTime() + REMINDER_WINDOW_START_MIN * 60_000);
    const windowEnd   = new Date(now.getTime() + REMINDER_WINDOW_END_MIN   * 60_000);

    logger.info(`[classReminder] Checking ${windowStart.toISOString()} → ${windowEnd.toISOString()}`);

    const snap = await db
      .collection('sessions')
      .where('status',    '==', 'scheduled')
      .where('startTime', '>=', admin.firestore.Timestamp.fromDate(windowStart))
      .where('startTime', '<',  admin.firestore.Timestamp.fromDate(windowEnd))
      .get();

    if (snap.empty) {
      logger.info('[classReminder] No sessions found.');
      return;
    }

    logger.info(`[classReminder] Found ${snap.size} sessions.`);

    for (const doc of snap.docs) {
      const data        = doc.data();
      const teacherId   = data['teacherId']  as string | undefined;
      const studentId   = data['studentId']  as string | undefined;
      const courseTitle = (data['subjectName'] ?? data['title'] ?? 'Buổi học') as string;
      const startTime   = (data['startTime'] as admin.firestore.Timestamp).toDate();
      const timeStr     = formatTime(startTime);

      // Dedup — đã gửi nhắc cho session này chưa?
      const alreadySent = await db
        .collection('notifications')
        .where('sessionId', '==', doc.id)
        .where('type',      '==', 'classReminder')
        .limit(1)
        .get();

      if (!alreadySent.empty) {
        logger.info(`[classReminder] Already sent for session=${doc.id}, skip.`);
        continue;
      }

      const title = 'Nhắc nhở buổi học';
      const body  = `Bạn có buổi học "${courseTitle}" lúc ${timeStr}. Hãy chuẩn bị sẵn sàng!`;

      const tasks: Promise<void>[] = [];

      if (teacherId) tasks.push(sendReminder({ userId: teacherId, sessionId: doc.id, title, body }));
      if (studentId) tasks.push(sendReminder({ userId: studentId, sessionId: doc.id, title, body }));

      await Promise.all(tasks);
    }

    logger.info('[classReminder] Done.');
  }
);