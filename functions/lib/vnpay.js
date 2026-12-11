"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.onSessionCompleted = exports.vnpayReturn = exports.vnpayIPN = exports.createVnpayUrl = void 0;
// functions/src/vnpay.ts
const functions = require("firebase-functions");
const admin = require("firebase-admin");
const crypto = require("crypto");
const params_1 = require("firebase-functions/params");
const https_1 = require("firebase-functions/v2/https");
if (!admin.apps.length)
    admin.initializeApp();
const db = admin.firestore();
// Mã bí mật VNPay nằm trong Secret Manager:
//   firebase functions:secrets:set VNPAY_HASH_SECRET
const VNP_HASH_SECRET = (0, params_1.defineSecret)('VNPAY_HASH_SECRET');
const VNP_TMN_CODE = 'H2WP1101';
const VNP_URL = 'https://sandbox.vnpayment.vn/paymentv2/vpcpay.html';
const VNP_RETURN_URL = 'https://vnpayreturn-hhk6gi4xdq-uc.a.run.app';
const TEACHER_SHARE = 0.60;
const M1 = 0.20, M2 = 0.40, M3 = 0.40;
// ── Ký / verify chữ ký VNPay ─────────────────────────────────
// Chuẩn VNPay 2.1.0: sort key, encodeURIComponent value, dấu cách → '+'.
const vnpEncode = (v) => encodeURIComponent(v).replace(/%20/g, '+');
function buildSignData(params, encode) {
    return Object.keys(params)
        .sort()
        .map(k => `${k}=${encode ? vnpEncode(String(params[k])) : String(params[k])}`)
        .join('&');
}
function hmacSha512(data) {
    return crypto
        .createHmac('sha512', VNP_HASH_SECRET.value())
        .update(Buffer.from(data, 'utf-8'))
        .digest('hex');
}
function verifySignature(params, receivedHash) {
    if (!receivedHash)
        return false;
    const cleanHash = String(receivedHash).trim().toLowerCase();
    if (cleanHash.length !== 128)
        return false;
    const filtered = Object.assign({}, params);
    delete filtered['vnp_SecureHash'];
    delete filtered['vnp_SecureHashType'];
    // VNPay ký trên giá trị đã encode. Trước đây chỉ verify trên giá trị
    // thô nên mọi giao dịch có dấu cách trong vnp_OrderInfo đều bị coi là
    // sai chữ ký → không xác nhận được đăng ký khóa học. Vẫn chấp nhận
    // dạng thô để script test_ipn.js cũ còn dùng được.
    const expected = Buffer.from(cleanHash, 'hex');
    return [true, false].some(encode => {
        const computed = Buffer.from(hmacSha512(buildSignData(filtered, encode)), 'hex');
        return computed.length === expected.length && crypto.timingSafeEqual(computed, expected);
    });
}
// Giờ Việt Nam dạng yyyyMMddHHmmss
function vnTime(d) {
    const t = new Date(d.getTime() + 7 * 3600 * 1000);
    const p = (n) => String(n).padStart(2, '0');
    return `${t.getUTCFullYear()}${p(t.getUTCMonth() + 1)}${p(t.getUTCDate())}` +
        `${p(t.getUTCHours())}${p(t.getUTCMinutes())}${p(t.getUTCSeconds())}`;
}
// Bỏ dấu tiếng Việt, chỉ giữ chữ/số/dấu cách cho vnp_OrderInfo
function toAscii(s) {
    return s
        .normalize('NFD')
        .replace(/[̀-ͯ]/g, '')
        .replace(/đ/g, 'd').replace(/Đ/g, 'D')
        .replace(/[^A-Za-z0-9 ]/g, ' ')
        .replace(/\s+/g, ' ')
        .trim()
        .slice(0, 200);
}
// ── Tạo URL thanh toán VNPay (app gọi qua httpsCallable) ─────
// Server tự lấy giá từ khóa học, app không giữ mã bí mật và
// không tự quyết định số tiền.
exports.createVnpayUrl = (0, https_1.onCall)({ secrets: [VNP_HASH_SECRET] }, async (request) => {
    var _a, _b;
    const uid = (_a = request.auth) === null || _a === void 0 ? void 0 : _a.uid;
    if (!uid)
        throw new https_1.HttpsError('unauthenticated', 'Bạn cần đăng nhập để thanh toán');
    const paymentId = String(((_b = request.data) === null || _b === void 0 ? void 0 : _b.paymentId) || '');
    if (!paymentId)
        throw new https_1.HttpsError('invalid-argument', 'Thiếu mã đơn thanh toán');
    const payRef = db.collection('payments').doc(paymentId);
    const paySnap = await payRef.get();
    if (!paySnap.exists)
        throw new https_1.HttpsError('not-found', 'Không tìm thấy đơn thanh toán');
    const pay = paySnap.data();
    if (pay['studentId'] !== uid) {
        throw new https_1.HttpsError('permission-denied', 'Đơn thanh toán không thuộc tài khoản này');
    }
    if (pay['status'] !== 'pending') {
        throw new https_1.HttpsError('failed-precondition', 'Đơn thanh toán không còn ở trạng thái chờ');
    }
    const courseSnap = await db.collection('courses').doc(pay['courseId']).get();
    if (!courseSnap.exists)
        throw new https_1.HttpsError('not-found', 'Khóa học không tồn tại');
    const course = courseSnap.data();
    const amount = Math.round(Number(course['pricePerCourse']));
    if (!(amount > 0))
        throw new https_1.HttpsError('failed-precondition', 'Khóa học chưa có giá hợp lệ');
    if (Number(pay['amount']) !== amount)
        await payRef.update({ amount });
    const forwarded = String(request.rawRequest.headers['x-forwarded-for'] || '').split(',')[0].trim();
    const ipAddr = forwarded || request.rawRequest.ip || '127.0.0.1';
    const now = new Date();
    const params = {
        vnp_Amount: String(amount * 100),
        vnp_Command: 'pay',
        vnp_CreateDate: vnTime(now),
        vnp_CurrCode: 'VND',
        vnp_ExpireDate: vnTime(new Date(now.getTime() + 15 * 60 * 1000)),
        vnp_IpAddr: ipAddr,
        vnp_Locale: 'vn',
        vnp_OrderInfo: toAscii(`Thanh toan khoa hoc ${course['title'] || pay['courseTitle'] || ''}`) || 'Thanh toan khoa hoc',
        vnp_OrderType: 'other',
        vnp_ReturnUrl: VNP_RETURN_URL,
        vnp_TmnCode: VNP_TMN_CODE,
        vnp_TxnRef: paymentId,
        vnp_Version: '2.1.0',
    };
    const signData = buildSignData(params, true);
    const secureHash = hmacSha512(signData);
    functions.logger.info(`[VNPay] URL created | txnRef=${paymentId} | amount=${amount} | uid=${uid}`);
    return { url: `${VNP_URL}?${signData}&vnp_SecureHash=${secureHash}` };
});
// ── VNPay IPN: server-to-server callback (nguồn sự thật chính) ─
exports.vnpayIPN = (0, https_1.onRequest)({ secrets: [VNP_HASH_SECRET] }, async (req, res) => {
    const params = req.query;
    const receivedHash = params['vnp_SecureHash'];
    if (!verifySignature(params, receivedHash)) {
        functions.logger.error('[VNPay IPN] Invalid signature');
        res.json({ RspCode: '97', Message: 'Invalid Signature' });
        return;
    }
    const txnRef = params['vnp_TxnRef'];
    const responseCode = params['vnp_ResponseCode'];
    const txnNo = params['vnp_TransactionNo'];
    try {
        const payRef = db.collection('payments').doc(txnRef);
        const paySnap = await payRef.get();
        if (!paySnap.exists) {
            res.json({ RspCode: '01', Message: 'Order not found' });
            return;
        }
        const pay = paySnap.data();
        if (Number(params['vnp_Amount']) !== Math.round(Number(pay['amount']) * 100)) {
            functions.logger.error(`[VNPay IPN] Invalid amount: ${params['vnp_Amount']} vs ${pay['amount']}`);
            res.json({ RspCode: '04', Message: 'Invalid amount' });
            return;
        }
        if (pay['status'] === 'completed') {
            res.json({ RspCode: '02', Message: 'Order already confirmed' });
            return;
        }
        if (responseCode === '00') {
            const enrollSnap = await db.collection('enrollments').doc(pay['enrollmentId']).get();
            const enroll = enrollSnap.data() || {};
            await _confirmPaymentAndCreateSessions({
                paymentId: txnRef,
                enrollmentId: pay['enrollmentId'],
                courseId: pay['courseId'],
                teacherId: pay['teacherId'],
                teacherName: pay['teacherName'],
                courseTitle: pay['courseTitle'],
                amount: pay['amount'],
                totalSessions: enroll['totalSessions'] || pay['totalSessions'] || 1,
                studentId: enroll['studentId'] || pay['studentId'],
                studentName: enroll['studentName'] || pay['studentName'],
                txnNo,
            });
            functions.logger.info(`[VNPay IPN] confirmed: ${txnRef}`);
        }
        else {
            await payRef.update({
                status: 'failed',
                failCode: responseCode,
                failedAt: admin.firestore.FieldValue.serverTimestamp(),
            });
            await db.collection('courses').doc(pay['courseId']).update({
                enrolledCount: admin.firestore.FieldValue.increment(-1),
            });
        }
        res.json({ RspCode: '00', Message: 'Confirm Success' });
    }
    catch (err) {
        functions.logger.error('[VNPay IPN] Error:', err);
        res.json({ RspCode: '99', Message: 'Unknown error' });
    }
});
// ── VNPay Return: fallback khi IPN chưa về ───────────────────
// Verify chữ ký trước — chỉ xử lý nếu IPN chưa xử lý (status vẫn pending)
exports.vnpayReturn = (0, https_1.onRequest)({ secrets: [VNP_HASH_SECRET] }, async (req, res) => {
    const params = req.query;
    const code = params['vnp_ResponseCode'];
    const txn = params['vnp_TxnRef'];
    const txnNo = params['vnp_TransactionNo'];
    const receivedHash = params['vnp_SecureHash'];
    const success = code === '00';
    // Verify chữ ký — bắt buộc dù là Return hay IPN
    functions.logger.info('[Return] code:', code, 'txn:', txn, 'hashLen:', receivedHash ? receivedHash.length : 0);
    const sigOk = verifySignature(params, receivedHash);
    functions.logger.info('[Return] sigOk:', sigOk);
    if (success && txn && sigOk) {
        try {
            const payRef = db.collection('payments').doc(txn);
            const paySnap = await payRef.get();
            if (paySnap.exists && paySnap.data()['status'] === 'pending') {
                // IPN chưa về — xử lý luôn tại đây
                const pay = paySnap.data();
                const enrollSnap = await db.collection('enrollments').doc(pay['enrollmentId']).get();
                const enroll = enrollSnap.data() || {};
                await _confirmPaymentAndCreateSessions({
                    paymentId: txn,
                    enrollmentId: pay['enrollmentId'],
                    courseId: pay['courseId'],
                    teacherId: pay['teacherId'],
                    teacherName: pay['teacherName'],
                    courseTitle: pay['courseTitle'],
                    amount: pay['amount'],
                    totalSessions: enroll['totalSessions'] || pay['totalSessions'] || 1,
                    studentId: enroll['studentId'] || pay['studentId'],
                    studentName: enroll['studentName'] || pay['studentName'],
                    txnNo,
                });
                functions.logger.info(`[VNPay Return] fallback confirmed: ${txn}`);
            }
        }
        catch (err) {
            functions.logger.error('[VNPay Return] Error:', err);
        }
    }
    // Render HTML kết quả
    const html = `<!DOCTYPE html>
<html lang="vi">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>${success ? 'Thanh toán thành công' : 'Thanh toán thất bại'}</title>
  <style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    body {
      font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif;
      background: #0a0f1e; color: white; min-height: 100vh;
      display: flex; align-items: center; justify-content: center;
    }
    .card {
      background: #1e293b; border-radius: 20px; padding: 40px 32px;
      text-align: center; max-width: 380px; width: 90%; border: 1px solid #334155;
    }
    .icon { font-size: 64px; margin-bottom: 20px; }
    h1 { font-size: 22px; font-weight: 700; margin-bottom: 10px; color: ${success ? '#4ade80' : '#f87171'}; }
    p { color: #94a3b8; font-size: 14px; line-height: 1.6; margin-bottom: 24px; }
    .btn {
      display: inline-block; background: #1d4ed8; color: white;
      padding: 14px 32px; border-radius: 12px; font-weight: 600;
      font-size: 15px; cursor: pointer; border: none; width: 100%;
    }
    .txn { font-size: 11px; color: #475569; margin-top: 16px; }
    .countdown { font-size: 12px; color: #64748b; margin-top: 12px; }
  </style>
</head>
<body>
  <div class="card">
    <div class="icon">${success ? '🎉' : '❌'}</div>
    <h1>${success ? 'Thanh toán thành công!' : 'Thanh toán thất bại'}</h1>
    <p>${success ? 'Khóa học đã được kích hoạt. Quay lại ứng dụng để bắt đầu học.' : 'Giao dịch không thành công. Vui lòng thử lại.'}</p>
    <button class="btn" onclick="window.close()">${success ? 'Đóng & Quay lại app' : 'Đóng'}</button>
    <p class="txn">Mã GD: ${txn || 'N/A'}</p>
    <p class="countdown" id="cd"></p>
  </div>
  <script>
    let s = 5;
    const el = document.getElementById('cd');
    const t = setInterval(() => {
      el.textContent = 'Tự đóng sau ' + s + ' giây...';
      if (--s < 0) { clearInterval(t); window.close(); }
    }, 1000);
  </script>
</body>
</html>`;
    res.setHeader('Content-Type', 'text/html; charset=utf-8');
    res.send(html);
});
// ── Firestore trigger: session completed → check payout ──────
const firestore_1 = require("firebase-functions/v2/firestore");
exports.onSessionCompleted = (0, firestore_1.onDocumentUpdated)('sessions/{sessionId}', async (event) => {
    const before = event.data.before.data();
    const after = event.data.after.data();
    if (before['status'] === after['status'] || after['status'] !== 'completed')
        return;
    const { courseId, teacherId } = after;
    if (!courseId || !teacherId)
        return;
    const sessionsSnap = await db.collection('sessions')
        .where('courseId', '==', courseId)
        .where('status', '==', 'completed')
        .get();
    const completed = sessionsSnap.size;
    const payoutsSnap = await db.collection('teacher_payouts')
        .where('courseId', '==', courseId)
        .where('teacherId', '==', teacherId)
        .where('status', '==', 'pending')
        .get();
    if (payoutsSnap.empty)
        return;
    const batch = db.batch();
    let count = 0;
    payoutsSnap.forEach(doc => {
        if (completed >= doc.data()['dueAfterSession']) {
            batch.update(doc.ref, {
                status: 'ready',
                readyAt: admin.firestore.FieldValue.serverTimestamp(),
            });
            count++;
        }
    });
    if (count > 0) {
        await batch.commit();
        functions.logger.info(`[Payout] ${count} milestones ready for course=${courseId}`);
    }
});
// ── Helper: generate sessions ─────────────────────────────────
function _generateSessions({ courseId, enrollmentId, teacherId, studentId, teacherName, studentName, courseTitle, startDate, totalSessions, scheduleEntries }) {
    const sessions = [];
    if (!scheduleEntries || scheduleEntries.length === 0)
        return sessions;
    const sorted = [...scheduleEntries].sort((a, b) => a.dayOfWeek - b.dayOfWeek);
    let currentDate = new Date(startDate);
    let count = 0;
    while (count < totalSessions) {
        for (const entry of sorted) {
            if (count >= totalSessions)
                break;
            const targetDay = entry.dayOfWeek === 7 ? 0 : entry.dayOfWeek;
            let date = new Date(currentDate);
            while (date.getDay() !== targetDay)
                date.setDate(date.getDate() + 1);
            const start = new Date(date);
            start.setHours(entry.hour, entry.minute, 0, 0);
            const end = new Date(start.getTime() + (entry.durationMinutes || 90) * 60 * 1000);
            sessions.push({
                bookingId: enrollmentId, courseId, teacherId, studentId,
                agoraChannel: `course_${courseId.substring(0, 6)}_${count + 1}`,
                startTime: admin.firestore.Timestamp.fromDate(start),
                endTime: admin.firestore.Timestamp.fromDate(end),
                status: 'scheduled',
                teacherName: teacherName || '',
                studentName: studentName || '',
                subjectName: courseTitle || '',
                sessionNumber: count + 1,
                totalSessions,
                type: 'course',
                createdAt: admin.firestore.FieldValue.serverTimestamp(),
            });
            count++;
        }
        currentDate.setDate(currentDate.getDate() + 7);
    }
    return sessions;
}
// ── Helper: confirm payment + tạo sessions + payout milestones ─
async function _confirmPaymentAndCreateSessions({ paymentId, enrollmentId, courseId, teacherId, teacherName, courseTitle, amount, totalSessions, studentId, studentName, txnNo }) {
    const courseSnap = await db.collection('courses').doc(courseId).get();
    if (!courseSnap.exists)
        throw new Error(`Course không tồn tại: ${courseId}`);
    const courseData = courseSnap.data();
    const scheduleEntries = courseData['scheduleEntries'] || [];
    const startDate = courseData['startDate'] ? courseData['startDate'].toDate() : new Date();
    const teacherRevenue = amount * TEACHER_SHARE;
    const s50 = Math.ceil(totalSessions * 0.5);
    const batch = db.batch();
    batch.update(db.collection('payments').doc(paymentId), {
        status: 'completed',
        vnpayTransactionNo: txnNo,
        paidAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    batch.update(db.collection('enrollments').doc(enrollmentId), { status: 'confirmed' });
    const sessions = _generateSessions({ courseId, enrollmentId, teacherId, studentId, teacherName, studentName, courseTitle, startDate, totalSessions, scheduleEntries });
    for (const s of sessions) {
        const sRef = db.collection('sessions').doc();
        batch.set(sRef, Object.assign(Object.assign({}, s), { sessionId: sRef.id }));
    }
    functions.logger.info(`[Sessions] Tạo ${sessions.length} buổi cho enrollment=${enrollmentId}`);
    for (const m of [
        { milestone: 1, pct: M1, due: 1 },
        { milestone: 2, pct: M2, due: s50 },
        { milestone: 3, pct: M3, due: totalSessions },
    ]) {
        const ref = db.collection('teacher_payouts').doc();
        batch.set(ref, {
            teacherId, teacherName, courseId, courseTitle, enrollmentId,
            milestone: m.milestone,
            amount: Math.round(teacherRevenue * m.pct),
            status: 'pending',
            dueAfterSession: m.due,
            totalSessions,
            createdAt: admin.firestore.FieldValue.serverTimestamp(),
        });
    }
    await batch.commit();
}
//# sourceMappingURL=vnpay.js.map