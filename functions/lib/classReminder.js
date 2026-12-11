"use strict";
// functions/src/classReminder.ts
//
// Cloud Function chạy mỗi 15 phút, tìm các session bắt đầu trong 30-45 phút tới
// → gửi FCM push thật về máy + ghi Firestore (để hiện trong app)
Object.defineProperty(exports, "__esModule", { value: true });
exports.classReminder = void 0;
const admin = require("firebase-admin");
const scheduler_1 = require("firebase-functions/v2/scheduler");
const firebase_functions_1 = require("firebase-functions");
if (!admin.apps.length)
    admin.initializeApp();
const db = admin.firestore();
const REMINDER_WINDOW_START_MIN = 30;
const REMINDER_WINDOW_END_MIN = 45;
// ── Lấy FCM token của user ────────────────────────────────────
async function getFcmToken(userId) {
    var _a, _b;
    const snap = await db.collection('users').doc(userId).get();
    return (_b = (_a = snap.data()) === null || _a === void 0 ? void 0 : _a['fcmToken']) !== null && _b !== void 0 ? _b : null;
}
// ── Gửi FCM push + ghi Firestore ─────────────────────────────
async function sendReminder(opts) {
    const { userId, sessionId, title, body } = opts;
    // Ghi Firestore (hiện trong app khi đang mở)
    await db.collection('notifications').add({
        userId,
        sessionId,
        type: 'classReminder',
        title,
        body,
        read: false,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    // Gửi FCM push (push về máy khi app tắt/nền)
    const token = await getFcmToken(userId);
    if (!token) {
        firebase_functions_1.logger.info(`[classReminder] No FCM token for user=${userId}, skipping push.`);
        return;
    }
    try {
        await admin.messaging().send({
            token,
            notification: { title, body },
            android: {
                notification: {
                    channelId: 'edu_app_high', // khớp với channel trong fcm_service.dart
                    priority: 'high',
                    sound: 'default',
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
        firebase_functions_1.logger.info(`[classReminder] ✅ FCM sent to user=${userId}`);
    }
    catch (err) {
        // Token hết hạn / invalid → xoá khỏi Firestore
        if (err.code === 'messaging/registration-token-not-registered' ||
            err.code === 'messaging/invalid-registration-token') {
            await db.collection('users').doc(userId).update({ fcmToken: admin.firestore.FieldValue.delete() });
            firebase_functions_1.logger.warn(`[classReminder] Invalid token for user=${userId}, removed.`);
        }
        else {
            firebase_functions_1.logger.error(`[classReminder] FCM error for user=${userId}:`, err);
        }
    }
}
function formatTime(date) {
    const h = String(date.getHours()).padStart(2, '0');
    const m = String(date.getMinutes()).padStart(2, '0');
    const d = String(date.getDate()).padStart(2, '0');
    const mo = String(date.getMonth() + 1).padStart(2, '0');
    return `${h}:${m} ngày ${d}/${mo}`;
}
// ── Cloud Function ────────────────────────────────────────────
exports.classReminder = (0, scheduler_1.onSchedule)({
    schedule: 'every 15 minutes',
    timeZone: 'Asia/Ho_Chi_Minh',
    retryCount: 1,
    maxRetrySeconds: 60,
}, async () => {
    var _a, _b;
    const now = new Date();
    const windowStart = new Date(now.getTime() + REMINDER_WINDOW_START_MIN * 60000);
    const windowEnd = new Date(now.getTime() + REMINDER_WINDOW_END_MIN * 60000);
    firebase_functions_1.logger.info(`[classReminder] Checking ${windowStart.toISOString()} → ${windowEnd.toISOString()}`);
    const snap = await db
        .collection('sessions')
        .where('status', '==', 'scheduled')
        .where('startTime', '>=', admin.firestore.Timestamp.fromDate(windowStart))
        .where('startTime', '<', admin.firestore.Timestamp.fromDate(windowEnd))
        .get();
    if (snap.empty) {
        firebase_functions_1.logger.info('[classReminder] No sessions found.');
        return;
    }
    firebase_functions_1.logger.info(`[classReminder] Found ${snap.size} sessions.`);
    for (const doc of snap.docs) {
        const data = doc.data();
        const teacherId = data['teacherId'];
        const studentId = data['studentId'];
        const courseTitle = ((_b = (_a = data['subjectName']) !== null && _a !== void 0 ? _a : data['title']) !== null && _b !== void 0 ? _b : 'Buổi học');
        const startTime = data['startTime'].toDate();
        const timeStr = formatTime(startTime);
        // Dedup — đã gửi nhắc cho session này chưa?
        const alreadySent = await db
            .collection('notifications')
            .where('sessionId', '==', doc.id)
            .where('type', '==', 'classReminder')
            .limit(1)
            .get();
        if (!alreadySent.empty) {
            firebase_functions_1.logger.info(`[classReminder] Already sent for session=${doc.id}, skip.`);
            continue;
        }
        const title = 'Nhắc nhở buổi học';
        const body = `Bạn có buổi học "${courseTitle}" lúc ${timeStr}. Hãy chuẩn bị sẵn sàng!`;
        const tasks = [];
        if (teacherId)
            tasks.push(sendReminder({ userId: teacherId, sessionId: doc.id, title, body }));
        if (studentId)
            tasks.push(sendReminder({ userId: studentId, sessionId: doc.id, title, body }));
        await Promise.all(tasks);
    }
    firebase_functions_1.logger.info('[classReminder] Done.');
});
//# sourceMappingURL=classReminder.js.map