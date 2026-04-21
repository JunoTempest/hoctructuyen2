// lib/features/payment/data/services/payment_service.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../../../core/constants/firestore_paths.dart';
import '../../domain/entities/teacher_payout_entity.dart';

const double kTeacherShare = 0.60;
const double kMilestone1Pct = 0.20;
const double kMilestone2Pct = 0.40;
const double kMilestone3Pct = 0.40;

class PaymentService {
  const PaymentService(this._db);
  final FirebaseFirestore _db;

  // ── 1. Tạo enrollment + payment (pending) ───────────────────
  Future<({String enrollmentId, String paymentId})> createEnrollment({
    required String courseId,
    required String studentId,
    required String teacherId,
    required double pricePerCourse,
    required int    totalSessions,
    required String courseTitle,
    required String studentName,
    required String teacherName,
  }) async {
    final batch = _db.batch();

    final enrollRef = _db.collection(FirestorePaths.enrollments).doc();
    batch.set(enrollRef, {
      'courseId':          courseId,
      'studentId':         studentId,
      'teacherId':         teacherId,
      'courseTitle':       courseTitle,
      'studentName':       studentName,
      'teacherName':       teacherName,
      'totalSessions':     totalSessions,
      'completedSessions': 0,
      'status':            'pending',
      'pricePerCourse':    pricePerCourse,
      'teacherRevenue':    pricePerCourse * kTeacherShare,
      'createdAt':         FieldValue.serverTimestamp(),
    });

    final payRef = _db.collection(FirestorePaths.payments).doc();
    batch.set(payRef, {
      'courseId':     courseId,
      'studentId':    studentId,
      'teacherId':    teacherId,
      'enrollmentId': enrollRef.id,
      'courseTitle':  courseTitle,
      'studentName':  studentName,
      'teacherName':  teacherName,
      'amount':       pricePerCourse,
      'status':       'pending',
      'createdAt':    FieldValue.serverTimestamp(),
    });

    batch.update(_db.collection(FirestorePaths.courses).doc(courseId), {
      'enrolledCount': FieldValue.increment(1),
    });

    await batch.commit();
    debugPrint('[Payment] enrollment created: ${enrollRef.id}');
    return (enrollmentId: enrollRef.id, paymentId: payRef.id);
  }

  // ── 2. Confirm payment (gọi sau VNPay callback) ─────────────
  Future<void> confirmPayment({
    required String paymentId,
    required String enrollmentId,
    required String courseId,
    required String teacherId,
    required String teacherName,
    required String courseTitle,
    required double pricePerCourse,
    required int    totalSessions,
    String? vnpayTxnRef,
    String? vnpayTransactionNo,
  }) async {
    final batch = _db.batch();
    final teacherRevenue = pricePerCourse * kTeacherShare;

    batch.update(_db.collection(FirestorePaths.payments).doc(paymentId), {
      'status':             'completed',
      if (vnpayTxnRef != null)        'vnpayTxnRef':        vnpayTxnRef,
      if (vnpayTransactionNo != null) 'vnpayTransactionNo': vnpayTransactionNo,
      'paidAt': FieldValue.serverTimestamp(),
    });

    batch.update(_db.collection(FirestorePaths.enrollments).doc(enrollmentId), {
      'status': 'confirmed',
    });

    // Tạo 3 payout milestones
    final milestones = _buildMilestones(
      teacherRevenue: teacherRevenue,
      totalSessions:  totalSessions,
      teacherId:      teacherId,
      teacherName:    teacherName,
      courseId:       courseId,
      courseTitle:    courseTitle,
      enrollmentId:   enrollmentId,
    );
    for (final m in milestones) {
      batch.set(_db.collection(FirestorePaths.teacherPayout).doc(), m);
    }

    await batch.commit();
    debugPrint('[Payment] confirmed: payment=$paymentId');
  }

  // ── 3. Trigger milestone khi session hoàn thành ─────────────
  Future<void> onSessionCompleted({
    required String courseId,
    required String teacherId,
    required int    completedSessionCount,
    required int    totalSessions,
  }) async {
    final snap = await _db.collection(FirestorePaths.teacherPayout)
        .where('courseId',  isEqualTo: courseId)
        .where('teacherId', isEqualTo: teacherId)
        .where('status',    isEqualTo: 'pending')
        .get();

    if (snap.docs.isEmpty) return;

    final batch = _db.batch();
    bool hasUpdate = false;
    for (final doc in snap.docs) {
      if (completedSessionCount >= (doc['dueAfterSession'] as int)) {
        batch.update(doc.reference, {
          'status':  'ready',
          'readyAt': FieldValue.serverTimestamp(),
        });
        hasUpdate = true;
      }
    }
    if (hasUpdate) await batch.commit();
  }

  // ── 4. Admin xác nhận đã chuyển khoản ───────────────────────
  Future<void> markPayoutPaid(String payoutId, {String? note}) async {
    await _db.collection(FirestorePaths.teacherPayout).doc(payoutId).update({
      'status': 'paid',
      'paidAt': FieldValue.serverTimestamp(),
      if (note != null) 'note': note,
    });
  }

  // ── 5. Check payment status (polling) ───────────────────────
  Future<String> getPaymentStatus(String paymentId) async {
    final snap = await _db.collection(FirestorePaths.payments).doc(paymentId).get();
    if (!snap.exists) return 'not_found';
    return snap.data()?['status'] as String? ?? 'pending';
  }

  // ── Helper: tạo 3 milestone records ─────────────────────────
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
      _m(1, kMilestone1Pct, 1,            teacherRevenue, totalSessions, teacherId, teacherName, courseId, courseTitle, enrollmentId),
      _m(2, kMilestone2Pct, s50,          teacherRevenue, totalSessions, teacherId, teacherName, courseId, courseTitle, enrollmentId),
      _m(3, kMilestone3Pct, totalSessions,teacherRevenue, totalSessions, teacherId, teacherName, courseId, courseTitle, enrollmentId),
    ];
  }

  Map<String, dynamic> _m(int milestone, double pct, int due,
      double rev, int total, String tid, String tname,
      String cid, String ctitle, String eid) => {
    'teacherId':       tid,
    'teacherName':     tname,
    'courseId':        cid,
    'courseTitle':     ctitle,
    'enrollmentId':    eid,
    'milestone':       milestone,
    'amount':          (rev * pct).roundToDouble(),
    'status':          'pending',
    'dueAfterSession': due,
    'totalSessions':   total,
    'createdAt':       FieldValue.serverTimestamp(),
  };
}
