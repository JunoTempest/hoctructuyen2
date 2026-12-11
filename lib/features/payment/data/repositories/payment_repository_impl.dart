// lib/features/payment/data/repositories/payment_repository_impl.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/services/notification_service.dart';
import '../../domain/entities/payment_entity.dart';
import '../../domain/entities/teacher_payout_entity.dart';
import '../../domain/repositories/payment_repository.dart';
import '../models/payment_model.dart';
import '../models/teacher_payout_model.dart';
import '../../domain/entities/enrollment_request.dart';

const double _kTeacherShare  = 0.60;
const double _kMilestone1Pct = 0.20;
const double _kMilestone2Pct = 0.40;
const double _kMilestone3Pct = 0.40;

class PaymentRepositoryImpl implements PaymentRepository {
  const PaymentRepositoryImpl(this._db, this._notif);
  final FirebaseFirestore _db;
  final NotificationService _notif;

  // ── Streams ────────────────────────────────────────────────

  @override
  Stream<List<PaymentEntity>> watchStudentPayments(String studentId) =>
      _db
          .collection(FirestorePaths.payments)
          .where('studentId', isEqualTo: studentId)
          .orderBy('createdAt', descending: true)
          .snapshots(includeMetadataChanges: false) // bỏ qua pending-write có serverTimestamp null
          .map((s) => s.docs
          .where((d) => d.data().containsKey('createdAt') && d['createdAt'] != null)
          .map((d) => PaymentModel.fromFirestore(d).toEntity())
          .toList());

  @override
  Stream<List<TeacherPayoutEntity>> watchTeacherPayouts(String teacherId) =>
      _db
          .collection(FirestorePaths.teacherPayout)
          .where('teacherId', isEqualTo: teacherId)
          .orderBy('createdAt', descending: true)
          .snapshots(includeMetadataChanges: false)
          .map((s) => s.docs
          .where((d) => d.data().containsKey('createdAt') && d['createdAt'] != null)
          .map((d) => TeacherPayoutModel.fromFirestore(d).toEntity())
          .toList());

  @override
  Stream<List<TeacherPayoutEntity>> watchPendingPayouts() =>
      _db
          .collection(FirestorePaths.teacherPayout)
          .where('status', isEqualTo: 'ready')
          .orderBy('readyAt', descending: false)
          .snapshots()
          .map((s) => s.docs
          .map((d) => TeacherPayoutModel.fromFirestore(d).toEntity())
          .toList());

  @override
  Stream<List<PaymentEntity>> watchAllPayments() =>
      _db
          .collection(FirestorePaths.payments)
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots()
          .map((s) => s.docs
          .map((d) => PaymentModel.fromFirestore(d).toEntity())
          .toList());

  @override
  Stream<String> watchPaymentStatus(String paymentId) {
    debugPrint('[PaymentRepo] 👀 watching payment status: $paymentId');
    return _db
        .collection(FirestorePaths.payments)
        .doc(paymentId)
        .snapshots()
        .map((snap) {
      final status = snap.data()?['status'] as String? ?? 'pending';
      debugPrint('[PaymentRepo] 🔔 payment $paymentId status → $status');
      return status;
    });
  }

  // ── Commands ────────────────────────────────────────────────

  @override
  Future<({String enrollmentId, String paymentId})> createEnrollment(
      EnrollmentRequest r) async {
    // ID cố định theo (courseId, studentId) — Firestore tự đảm bảo MỖI
    // học sinh chỉ có DUY NHẤT 1 document enrollment cho 1 khóa học, dù
    // bấm mua nhiều lần / mạng lag / 2 request đến gần như đồng thời.
    // Trước đây dùng ID ngẫu nhiên + query check trùng kiểu "đọc rồi mới
    // quyết định tạo" → có khoảng hở race condition: 2 request cùng đọc
    // thấy "chưa có ai" rồi cùng tạo mới, sinh ra 2 enrollment cho cùng
    // 1 khóa, và enrolledCount bị tăng đúp không kiểm soát.
    final enrollRef = _db
        .collection(FirestorePaths.enrollments)
        .doc('${r.courseId}_${r.studentId}');

    String? newPaymentId;
    bool reuse = false;

    await _db.runTransaction((tx) async {
      final courseRef = _db.collection(FirestorePaths.courses).doc(r.courseId);
      final courseSnap = await tx.get(courseRef);
      if (!courseSnap.exists) throw Exception('Khóa học không tồn tại');
      final courseData = courseSnap.data()!;
      final maxStudents    = courseData['maxStudents']   as int? ?? 0;
      final enrolledCount  = courseData['enrolledCount'] as int? ?? 0;
      final courseStatus   = courseData['status']        as String?;

      final existingSnap = await tx.get(enrollRef);
      if (existingSnap.exists) {
        final data = existingSnap.data()!;
        final status = data['status'] as String? ?? 'pending';

        // Đã thanh toán xong (confirmed) hoặc đã học xong (completed)
        // → chặn TUYỆT ĐỐI, không cho mua lại khóa đã mua thành công.
        // (Trước đây chỉ chặn 'pending'/'confirmed', BỎ SÓT 'completed'
        // — đây chính là lỗi khiến mua được khóa đã học xong rồi.)
        if (status == 'confirmed' || status == 'completed') {
          throw Exception('Bạn đã đăng ký và thanh toán khóa học này rồi');
        }

        if (status == 'pending') {
          // Đơn pending cũ (đang chờ thanh toán) → tái sử dụng, không
          // tạo enrollment mới, không tăng enrolledCount lần 2.
          reuse = true;
          return;
        }
        // status == 'cancelled' → coi như mua lại từ đầu, rơi xuống dưới.
      }

      if (enrolledCount >= maxStudents) {
        throw Exception('Khóa học đã đầy');
      }
      if (courseStatus != 'open') {
        throw Exception('Khóa học không còn nhận đăng ký');
      }

      final payRef = _db.collection(FirestorePaths.payments).doc();
      newPaymentId = payRef.id;

      tx.set(enrollRef, {
        'courseId':          r.courseId,
        'studentId':         r.studentId,
        'teacherId':         r.teacherId,
        'courseTitle':       r.courseTitle,
        'studentName':       r.studentName,
        'teacherName':       r.teacherName,
        'totalSessions':     r.totalSessions,
        'completedSessions': 0,
        'status':            'pending',
        'pricePerCourse':    r.pricePerCourse,
        'teacherRevenue':    r.pricePerCourse * _kTeacherShare,
        'createdAt':         FieldValue.serverTimestamp(),
      });

      tx.set(payRef, {
        'courseId':     r.courseId,
        'studentId':    r.studentId,
        'teacherId':    r.teacherId,
        'enrollmentId': enrollRef.id,
        'courseTitle':  r.courseTitle,
        'studentName':  r.studentName,
        'teacherName':  r.teacherName,
        'amount':       r.pricePerCourse,
        'status':       'pending',
        'createdAt':    FieldValue.serverTimestamp(),
      });

      tx.update(courseRef, {
        'enrolledCount': FieldValue.increment(1),
        if (enrolledCount + 1 >= maxStudents) 'status': 'full',
      });
    });

    // Nếu tái sử dụng đơn pending cũ, tìm lại payment tương ứng (ngoài
    // transaction vì cần query — Firestore transaction không hỗ trợ
    // query, chỉ hỗ trợ get() theo doc ref cụ thể).
    if (reuse) {
      final existingPay = await _db
          .collection(FirestorePaths.payments)
          .where('enrollmentId', isEqualTo: enrollRef.id)
          .where('status', isEqualTo: 'pending')
          .limit(1)
          .get();
      if (existingPay.docs.isNotEmpty) {
        debugPrint('[PaymentRepo] ♻️ reusing existing enrollment=${enrollRef.id} payment=${existingPay.docs.first.id}');
        return (enrollmentId: enrollRef.id, paymentId: existingPay.docs.first.id);
      }
      // Không tìm thấy payment pending tương ứng (dữ liệu cũ/lỗi) → tạo
      // payment mới cho enrollment pending đã có, không tạo enrollment.
      final payRef = _db.collection(FirestorePaths.payments).doc();
      await payRef.set({
        'courseId':     r.courseId,
        'studentId':    r.studentId,
        'teacherId':    r.teacherId,
        'enrollmentId': enrollRef.id,
        'courseTitle':  r.courseTitle,
        'studentName':  r.studentName,
        'teacherName':  r.teacherName,
        'amount':       r.pricePerCourse,
        'status':       'pending',
        'createdAt':    FieldValue.serverTimestamp(),
      });
      return (enrollmentId: enrollRef.id, paymentId: payRef.id);
    }

    debugPrint(
        '[PaymentRepo] ✅ enrollment=${enrollRef.id} payment=$newPaymentId amount=${r.pricePerCourse} student=${r.studentId}');
    return (enrollmentId: enrollRef.id, paymentId: newPaymentId!);
  }


  // FIX: cancel enrollment + payment khi user đóng PaymentScreen
  // Chỉ cancel nếu payment vẫn pending (chưa thanh toán)
  @override
  Future<void> cancelPendingEnrollment({
    required String enrollmentId,
    required String paymentId,
    required String courseId,
  }) async {
    try {
      // Kiểm tra payment status trước — nếu đã completed thì không cancel
      final paySnap = await _db
          .collection(FirestorePaths.payments)
          .doc(paymentId)
          .get();

      if (!paySnap.exists) return;
      final payStatus = paySnap.data()?['status'] as String? ?? 'pending';
      if (payStatus != 'pending') {
        debugPrint('[PaymentRepo] ⏭️ cancelPendingEnrollment skipped — payment status=$payStatus');
        return;
      }

      final courseRef = _db.collection(FirestorePaths.courses).doc(courseId);
      final courseSnap = await courseRef.get();
      final courseData = courseSnap.data();
      final wasFull = courseData?['status'] == 'full';

      final batch = _db.batch();
      batch.update(
        _db.collection(FirestorePaths.payments).doc(paymentId),
        {'status': 'cancelled', 'cancelledAt': FieldValue.serverTimestamp()},
      );
      batch.update(
        _db.collection(FirestorePaths.enrollments).doc(enrollmentId),
        {'status': 'cancelled', 'cancelledAt': FieldValue.serverTimestamp()},
      );
      batch.update(courseRef, {
        'enrolledCount': FieldValue.increment(-1),
        // Nếu khóa đang 'full' mà có người huỷ đăng ký (chưa thanh toán
        // xong) → mở lại 'open' vì giờ đã có chỗ trống.
        if (wasFull) 'status': 'open',
      });
      await batch.commit();
      debugPrint('[PaymentRepo] 🚫 cancelPendingEnrollment: enrollment=$enrollmentId payment=$paymentId');
    } catch (e) {
      debugPrint('[PaymentRepo] ⚠️ cancelPendingEnrollment error: $e');
    }
  }

  @override
  Future<void> confirmPayment(ConfirmPaymentRequest r) async {
    final batch          = _db.batch();
    final teacherRevenue = r.pricePerCourse * _kTeacherShare;

    batch.update(
        _db.collection(FirestorePaths.payments).doc(r.paymentId), {
      'status': 'completed',
      if (r.vnpayTxnRef != null)        'vnpayTxnRef':        r.vnpayTxnRef,
      if (r.vnpayTransactionNo != null) 'vnpayTransactionNo': r.vnpayTransactionNo,
      'paidAt': FieldValue.serverTimestamp(),
    });

    batch.update(
        _db.collection(FirestorePaths.enrollments).doc(r.enrollmentId),
        {'status': 'confirmed'});

    for (final m in _buildMilestones(
      teacherRevenue: teacherRevenue,
      totalSessions:  r.totalSessions,
      teacherId:      r.teacherId,
      teacherName:    r.teacherName,
      courseId:       r.courseId,
      courseTitle:    r.courseTitle,
      enrollmentId:   r.enrollmentId,
    )) {
      batch.set(_db.collection(FirestorePaths.teacherPayout).doc(), m);
    }

    await batch.commit();

    await _notif.sendPaymentReceived(
      studentId:   r.studentId,
      courseTitle: r.courseTitle,
      amount:      r.pricePerCourse,
    );

    debugPrint(
        '[PaymentRepo] ✅ confirmPayment: payment=${r.paymentId} enrollment=${r.enrollmentId}');
  }

  @override
  Future<void> onSessionCompleted(SessionCompletedRequest r) async {
    final snap = await _db
        .collection(FirestorePaths.teacherPayout)
        .where('courseId',  isEqualTo: r.courseId)
        .where('teacherId', isEqualTo: r.teacherId)
        .where('status',    isEqualTo: 'pending')
        .get();

    if (snap.docs.isEmpty) return;

    final batch    = _db.batch();
    bool hasUpdate = false;

    for (final doc in snap.docs) {
      if (r.completedSessionCount >= (doc['dueAfterSession'] as int)) {
        batch.update(doc.reference, {
          'status':  'ready',
          'readyAt': FieldValue.serverTimestamp(),
        });
        hasUpdate = true;
      }
    }
    if (hasUpdate) await batch.commit();
  }

  @override
  Future<void> markPayoutPaid(String payoutId, {String? note}) async {
    await _db
        .collection(FirestorePaths.teacherPayout)
        .doc(payoutId)
        .update({
      'status': 'paid',
      'paidAt': FieldValue.serverTimestamp(),
      if (note != null) 'note': note,
    });
  }

  @override
  Future<String> getPaymentStatus(String paymentId) async {
    final snap = await _db
        .collection(FirestorePaths.payments)
        .doc(paymentId)
        .get();
    if (!snap.exists) return 'not_found';
    return snap.data()?['status'] as String? ?? 'pending';
  }

  // ── Private ─────────────────────────────────────────────────

  List<Map<String, dynamic>> _buildMilestones({
    required double teacherRevenue,
    required int    totalSessions,
    required String teacherId,
    required String teacherName,
    required String courseId,
    required String courseTitle,
    required String enrollmentId,
  }) {
    final s50 = (totalSessions * 0.5).ceil();
    return [
      _milestone(1, _kMilestone1Pct, 1,            teacherRevenue, totalSessions, teacherId, teacherName, courseId, courseTitle, enrollmentId),
      _milestone(2, _kMilestone2Pct, s50,           teacherRevenue, totalSessions, teacherId, teacherName, courseId, courseTitle, enrollmentId),
      _milestone(3, _kMilestone3Pct, totalSessions, teacherRevenue, totalSessions, teacherId, teacherName, courseId, courseTitle, enrollmentId),
    ];
  }

  Map<String, dynamic> _milestone(
      int milestone, double pct, int dueAfter,
      double rev, int total,
      String tid, String tname, String cid, String ctitle, String eid,
      ) =>
      {
        'teacherId':       tid,
        'teacherName':     tname,
        'courseId':        cid,
        'courseTitle':     ctitle,
        'enrollmentId':    eid,
        'milestone':       milestone,
        'amount':          (rev * pct).roundToDouble(),
        'status':          'pending',
        'dueAfterSession': dueAfter,
        'totalSessions':   total,
        'createdAt':       FieldValue.serverTimestamp(),
      };
}