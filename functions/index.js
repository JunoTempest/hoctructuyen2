const functions = require('firebase-functions');
const admin     = require('firebase-admin');
const crypto    = require('crypto');

admin.initializeApp();
const db = admin.firestore();

const VNP_HASH_SECRET = process.env.VNP_HASH_SECRET || 'Q3H0ZRI5Q99QPO8ADP9PHPWJOXQYQSOF';
const TEACHER_SHARE   = 0.60;
const M1 = 0.20, M2 = 0.40, M3 = 0.40;

// ── Verify chữ ký VNPay ──────────────────────────────────────
function verifySignature(params) {
  const secureHash = params['vnp_SecureHash'];
  if (!secureHash) return false;

  const filtered = Object.fromEntries(
    Object.entries(params).filter(
      ([k]) => k !== 'vnp_SecureHash' && k !== 'vnp_SecureHashType'
    )
  );

  const sortedKeys = Object.keys(filtered).sort();
  const p = new URLSearchParams();
  sortedKeys.forEach(k => p.append(k, filtered[k]));
  const queryStr = p.toString();

  const computed = crypto.createHmac('sha512', VNP_HASH_SECRET)
    .update(queryStr)
    .digest('hex');

  return computed === secureHash.toLowerCase();
}

// ── VNPay IPN: server-to-server callback ─────────────────────
exports.vnpayIPN = functions.https.onRequest(async (req, res) => {
  const params = req.query;
  if (!verifySignature(params)) {
    console.error('[VNPay IPN] Invalid signature');
    return res.json({ RspCode: '97', Message: 'Invalid Signature' });
  }

  const txnRef       = params['vnp_TxnRef'];
  const responseCode = params['vnp_ResponseCode'];
  const txnNo        = params['vnp_TransactionNo'];

  try {
    const payRef  = db.collection('payments').doc(txnRef);
    const paySnap = await payRef.get();
    if (!paySnap.exists) {
      return res.json({ RspCode: '01', Message: 'Order not found' });
    }
    const pay = paySnap.data();
    if (pay.status === 'completed') {
      return res.json({ RspCode: '02', Message: 'Order already confirmed' });
    }

    if (responseCode === '00') {
      const enrollSnap = await db.collection('enrollments').doc(pay.enrollmentId).get();
      const enroll     = enrollSnap.data() || {};

      await _confirmPaymentAndCreateSessions({
        paymentId:     txnRef,
        enrollmentId:  pay.enrollmentId,
        courseId:      pay.courseId,
        teacherId:     pay.teacherId,
        teacherName:   pay.teacherName,
        courseTitle:   pay.courseTitle,
        amount:        pay.amount,
        totalSessions: enroll.totalSessions || pay.totalSessions || 1,
        studentId:     enroll.studentId    || pay.studentId,
        studentName:   enroll.studentName  || pay.studentName,
        txnNo,
      });
      console.log(`[VNPay IPN] confirmed + sessions created: ${txnRef}`);
    } else {
      await payRef.update({
        status:   'failed',
        failCode: responseCode,
        failedAt: admin.firestore.FieldValue.serverTimestamp(),
      });
      await db.collection('courses').doc(pay.courseId).update({
        enrolledCount: admin.firestore.FieldValue.increment(-1),
      });
      console.log(`[VNPay IPN] failed: ${txnRef} code=${responseCode}`);
    }
    return res.json({ RspCode: '00', Message: 'Confirm Success' });
  } catch (err) {
    console.error('[VNPay IPN] Error:', err);
    return res.json({ RspCode: '99', Message: 'Unknown error' });
  }
});

// ── VNPay Return: hiển thị trang kết quả, app tự polling ─────
// Không cần domain riêng — dùng luôn URL Cloud Function này làm returnUrl
exports.vnpayReturn = functions.https.onRequest((req, res) => {
  const code = req.query['vnp_ResponseCode'];
  const txn  = req.query['vnp_TxnRef'];
  const success = code === '00';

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
      background: #0a0f1e;
      color: white;
      min-height: 100vh;
      display: flex;
      align-items: center;
      justify-content: center;
    }
    .card {
      background: #1e293b;
      border-radius: 20px;
      padding: 40px 32px;
      text-align: center;
      max-width: 380px;
      width: 90%;
      border: 1px solid #334155;
    }
    .icon {
      font-size: 64px;
      margin-bottom: 20px;
    }
    h1 {
      font-size: 22px;
      font-weight: 700;
      margin-bottom: 10px;
      color: ${success ? '#4ade80' : '#f87171'};
    }
    p {
      color: #94a3b8;
      font-size: 14px;
      line-height: 1.6;
      margin-bottom: 24px;
    }
    .btn {
      display: inline-block;
      background: #1d4ed8;
      color: white;
      padding: 14px 32px;
      border-radius: 12px;
      text-decoration: none;
      font-weight: 600;
      font-size: 15px;
      cursor: pointer;
      border: none;
      width: 100%;
    }
    .txn {
      font-size: 11px;
      color: #475569;
      margin-top: 16px;
    }
    .countdown {
      font-size: 12px;
      color: #64748b;
      margin-top: 12px;
    }
  </style>
</head>
<body>
  <div class="card">
    <div class="icon">${success ? '🎉' : '❌'}</div>
    <h1>${success ? 'Thanh toán thành công!' : 'Thanh toán thất bại'}</h1>
    <p>${success
      ? 'Khóa học đã được kích hoạt. Quay lại ứng dụng để bắt đầu học.'
      : 'Giao dịch không thành công. Vui lòng thử lại.'
    }</p>
    <button class="btn" onclick="window.close()">
      ${success ? 'Đóng & Quay lại app' : 'Đóng'}
    </button>
    <p class="txn">Mã GD: ${txn || 'N/A'}</p>
    <p class="countdown" id="cd"></p>
  </div>
  <script>
    // Tự đóng tab sau 5 giây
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
exports.onSessionCompleted = functions.firestore
  .document('sessions/{sessionId}')
  .onUpdate(async (change) => {
    const before = change.before.data();
    const after  = change.after.data();
    if (before.status === after.status || after.status !== 'completed') return;

    const { courseId, teacherId } = after;
    if (!courseId || !teacherId) return;

    const sessionsSnap = await db.collection('sessions')
      .where('courseId', '==', courseId)
      .where('status',   '==', 'completed')
      .get();
    const completed = sessionsSnap.size;

    const payoutsSnap = await db.collection('teacher_payouts')
      .where('courseId',  '==', courseId)
      .where('teacherId', '==', teacherId)
      .where('status',    '==', 'pending')
      .get();

    if (payoutsSnap.empty) return;

    const batch = db.batch();
    let count = 0;
    payoutsSnap.forEach(doc => {
      if (completed >= doc.data().dueAfterSession) {
        batch.update(doc.ref, {
          status:  'ready',
          readyAt: admin.firestore.FieldValue.serverTimestamp(),
        });
        count++;
      }
    });
    if (count > 0) {
      await batch.commit();
      console.log(`[Payout] ${count} milestones ready for course=${courseId}`);
    }
  });

// ── Helper: generate sessions theo lịch khóa học ─────────────
function _generateSessions({
  courseId, enrollmentId, teacherId, studentId,
  teacherName, studentName, courseTitle,
  startDate, totalSessions, scheduleEntries,
}) {
  const sessions = [];
  if (!scheduleEntries || scheduleEntries.length === 0) return sessions;

  const sorted = [...scheduleEntries].sort((a, b) => a.dayOfWeek - b.dayOfWeek);
  let currentDate = new Date(startDate);
  let count = 0;

  while (count < totalSessions) {
    for (const entry of sorted) {
      if (count >= totalSessions) break;

      const targetDay = entry.dayOfWeek === 7 ? 0 : entry.dayOfWeek;
      let date = new Date(currentDate);
      while (date.getDay() !== targetDay) {
        date.setDate(date.getDate() + 1);
      }

      const start = new Date(date);
      start.setHours(entry.hour, entry.minute, 0, 0);
      const end = new Date(start.getTime() + (entry.durationMinutes || 90) * 60 * 1000);

      sessions.push({
        bookingId:     enrollmentId,
        courseId,
        teacherId,
        studentId,
        agoraChannel:  `course_${courseId.substring(0, 6)}_${count + 1}`,
        startTime:     admin.firestore.Timestamp.fromDate(start),
        endTime:       admin.firestore.Timestamp.fromDate(end),
        status:        'scheduled',
        teacherName:   teacherName || '',
        studentName:   studentName || '',
        subjectName:   courseTitle || '',
        sessionNumber: count + 1,
        totalSessions,
        type:          'course',
        createdAt:     admin.firestore.FieldValue.serverTimestamp(),
      });
      count++;
    }
    currentDate.setDate(currentDate.getDate() + 7);
  }

  return sessions;
}

// ── Helper: confirm payment + tạo sessions + payout milestones ─
async function _confirmPaymentAndCreateSessions({
  paymentId, enrollmentId, courseId, teacherId, teacherName,
  courseTitle, amount, totalSessions, studentId, studentName, txnNo,
}) {
  const courseSnap = await db.collection('courses').doc(courseId).get();
  if (!courseSnap.exists) throw new Error(`Course không tồn tại: ${courseId}`);
  const courseData = courseSnap.data();

  const scheduleEntries = courseData.scheduleEntries || [];
  const startDate = courseData.startDate
    ? courseData.startDate.toDate()
    : new Date();

  const teacherRevenue = amount * TEACHER_SHARE;
  const s50   = Math.ceil(totalSessions * 0.5);
  const batch = db.batch();

  batch.update(db.collection('payments').doc(paymentId), {
    status:             'completed',
    vnpayTransactionNo: txnNo,
    paidAt:             admin.firestore.FieldValue.serverTimestamp(),
  });

  batch.update(db.collection('enrollments').doc(enrollmentId), {
    status: 'confirmed',
  });

  const sessions = _generateSessions({
    courseId, enrollmentId, teacherId, studentId,
    teacherName, studentName, courseTitle,
    startDate, totalSessions, scheduleEntries,
  });
  for (const s of sessions) {
    const sRef = db.collection('sessions').doc();
    batch.set(sRef, { ...s, sessionId: sRef.id });
  }
  console.log(`[Sessions] Tạo ${sessions.length} buổi cho enrollment=${enrollmentId}`);

  for (const m of [
    { milestone: 1, pct: M1, due: 1            },
    { milestone: 2, pct: M2, due: s50          },
    { milestone: 3, pct: M3, due: totalSessions },
  ]) {
    const ref = db.collection('teacher_payouts').doc();
    batch.set(ref, {
      teacherId, teacherName, courseId, courseTitle, enrollmentId,
      milestone:       m.milestone,
      amount:          Math.round(teacherRevenue * m.pct),
      status:          'pending',
      dueAfterSession: m.due,
      totalSessions,
      createdAt:       admin.firestore.FieldValue.serverTimestamp(),
    });
  }

  await batch.commit();
}