// functions/src/vnpay_ipn.ts
// Firebase Cloud Function — Xử lý VNPay IPN (Instant Payment Notification)
// Deploy: firebase deploy --only functions:vnpayIpn
//
// Cấu hình trong VNPay merchant portal:
//   IPN URL: https://<region>-<project>.cloudfunctions.net/vnpayIpn
//
// Đây là giải pháp ĐÚNG để không phụ thuộc admin:
// VNPay gọi IPN → Cloud Function confirm payment → enrollment = 'confirmed' → HS vào học ngay

import * as functions from 'firebase-functions';
import * as admin from 'firebase-admin';
import * as crypto from 'crypto';

if (!admin.apps.length) admin.initializeApp();
const db = admin.firestore();

const HASH_SECRET = 'Q3H0ZRI5Q99QPO8ADP9PHPWJOXQYQSOF';
const TEACHER_SHARE = 0.60;

// ── Hàm xác minh chữ ký VNPay ───────────────────────────────
function verifySignature(params: Record<string, string>): boolean {
  const received = params['vnp_SecureHash'];
  if (!received) return false;

  const filtered = { ...params };
  delete filtered['vnp_SecureHash'];
  delete filtered['vnp_SecureHashType'];

  const sortedKeys = Object.keys(filtered).sort();
  const hashData = sortedKeys.map(k => `${k}=${filtered[k]}`).join('&');

  const computed = crypto
    .createHmac('sha512', HASH_SECRET)
    .update(Buffer.from(hashData, 'utf-8'))
    .digest('hex');

  return computed === received.toLowerCase();
}

// ── Cloud Function: VNPay IPN endpoint ──────────────────────
export const vnpayIpn = functions.https.onRequest(async (req, res) => {
  try {
    const params = req.query as Record<string, string>;

    // 1. Xác minh chữ ký
    if (!verifySignature(params)) {
      functions.logger.error('[IPN] Sai chữ ký', params);
      res.json({ RspCode: '97', Message: 'Invalid signature' });
      return;
    }

    const responseCode    = params['vnp_ResponseCode'];
    const transactionStatus = params['vnp_TransactionStatus'];
    const txnRef          = params['vnp_TxnRef'];       // = paymentId
    const vnpayTxnNo      = params['vnp_TransactionNo'];
    const amount          = parseInt(params['vnp_Amount']) / 100; // VNPay gửi x100

    if (!txnRef) {
      res.json({ RspCode: '01', Message: 'Missing txnRef' });
      return;
    }

    // 2. Kiểm tra payment trong Firestore
    const payRef  = db.collection('payments').doc(txnRef);
    const paySnap = await payRef.get();

    if (!paySnap.exists) {
      functions.logger.error('[IPN] Không tìm thấy payment:', txnRef);
      res.json({ RspCode: '01', Message: 'Order not found' });
      return;
    }

    const payData = paySnap.data()!;

    // 3. Kiểm tra đã xử lý rồi chưa (idempotent)
    if (payData.status === 'completed') {
      res.json({ RspCode: '00', Message: 'Already confirmed' });
      return;
    }

    // 4. Kiểm tra số tiền khớp
    if (Math.abs(payData.amount - amount) > 1) {
      functions.logger.error('[IPN] Số tiền không khớp', { expected: payData.amount, got: amount });
      res.json({ RspCode: '04', Message: 'Invalid amount' });
      return;
    }

    // 5. Chỉ confirm khi VNPay báo thành công
    if (responseCode !== '00' || transactionStatus !== '00') {
      // Thanh toán thất bại — cập nhật trạng thái failed
      await payRef.update({
        status: 'failed',
        vnpayResponseCode: responseCode,
        failedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      res.json({ RspCode: '00', Message: 'Confirmed failure' });
      return;
    }

    // 6. ✅ Thanh toán thành công — confirm tự động, KHÔNG cần admin
    const enrollmentId = payData.enrollmentId as string;
    const courseId     = payData.courseId     as string;
    const teacherId    = payData.teacherId    as string;
    const teacherName  = payData.teacherName  as string;
    const courseTitle  = payData.courseTitle  as string;
    const price        = payData.amount       as number;
    const totalSessions = payData.totalSessions as number ?? 10;
    const teacherRevenue = price * TEACHER_SHARE;

    const batch = db.batch();

    // Cập nhật payment → completed
    batch.update(payRef, {
      status:             'completed',
      vnpayTxnRef:        txnRef,
      vnpayTransactionNo: vnpayTxnNo,
      paidAt:             admin.firestore.FieldValue.serverTimestamp(),
    });

    // Cập nhật enrollment → confirmed (HS vào học ngay)
    batch.update(db.collection('enrollments').doc(enrollmentId), {
      status: 'confirmed',
    });

    // Tạo 3 payout milestones cho giáo viên
    const s50 = Math.ceil(totalSessions * 0.5);
    const milestones = [
      { milestone: 1, pct: 0.20, due: 1 },
      { milestone: 2, pct: 0.40, due: s50 },
      { milestone: 3, pct: 0.40, due: totalSessions },
    ];
    for (const m of milestones) {
      batch.set(db.collection('teacherPayouts').doc(), {
        teacherId,
        teacherName,
        courseId,
        courseTitle,
        enrollmentId,
        milestone:       m.milestone,
        amount:          Math.round(teacherRevenue * m.pct),
        status:          'pending',
        dueAfterSession: m.due,
        totalSessions,
        createdAt:       admin.firestore.FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
    functions.logger.info('[IPN] ✅ Confirmed payment:', txnRef);

    // VNPay yêu cầu trả về RspCode '00' để biết đã nhận IPN
    res.json({ RspCode: '00', Message: 'Confirm Success' });

  } catch (err) {
    functions.logger.error('[IPN] Error:', err);
    res.json({ RspCode: '99', Message: 'Internal error' });
  }
});