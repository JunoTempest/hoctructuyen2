// lib/features/payment/presentation/providers/payment_provider.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/di/firebase_providers.dart';
import '../../data/models/payment_model.dart';
import '../../data/models/teacher_payout_model.dart';
import '../../data/services/payment_service.dart';
import '../../domain/entities/payment_entity.dart';
import '../../domain/entities/teacher_payout_entity.dart';

part 'payment_provider.g.dart';

// ── Service provider ─────────────────────────────────────────
final paymentServiceProvider = Provider<PaymentService>((ref) =>
    PaymentService(ref.watch(firebaseFirestoreProvider)));

// ── Stream: lịch sử payment của HS ──────────────────────────
@riverpod
Stream<List<PaymentEntity>> studentPayments(Ref ref, String studentId) =>
    ref.watch(firebaseFirestoreProvider)
        .collection(FirestorePaths.payments)
        .where('studentId', isEqualTo: studentId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs
        .map((d) => PaymentModel.fromFirestore(d).toEntity())
        .toList());

// ── Stream: payout của GV ────────────────────────────────────
@riverpod
Stream<List<TeacherPayoutEntity>> teacherPayouts(Ref ref, String teacherId) =>
    ref.watch(firebaseFirestoreProvider)
        .collection(FirestorePaths.teacherPayout)
        .where('teacherId', isEqualTo: teacherId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs
        .map((d) => TeacherPayoutModel.fromFirestore(d).toEntity())
        .toList());

// ── Stream: tất cả payout pending (admin) ───────────────────
@riverpod
Stream<List<TeacherPayoutEntity>> pendingPayouts(Ref ref) =>
    ref.watch(firebaseFirestoreProvider)
        .collection(FirestorePaths.teacherPayout)
        .where('status', isEqualTo: 'ready') // sẵn sàng chuyển khoản
        .orderBy('readyAt', descending: false)
        .snapshots()
        .map((s) => s.docs
        .map((d) => TeacherPayoutModel.fromFirestore(d).toEntity())
        .toList());

// ── Stream: tất cả payment (admin) ───────────────────────────
@riverpod
Stream<List<PaymentEntity>> allPayments(Ref ref) =>
    ref.watch(firebaseFirestoreProvider)
        .collection(FirestorePaths.payments)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots()
        .map((s) => s.docs
        .map((d) => PaymentModel.fromFirestore(d).toEntity())
        .toList());

// ── ViewModel: thao tác thanh toán ───────────────────────────
@riverpod
class PaymentViewModel extends _$PaymentViewModel {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  PaymentService get _svc => ref.read(paymentServiceProvider);

  /// HS đăng ký khóa → tạo enrollment + payment
  Future<({String enrollmentId, String paymentId})?> enroll({
    required String courseId,
    required String studentId,
    required String teacherId,
    required double pricePerCourse,
    required int    totalSessions,
    required String courseTitle,
    required String studentName,
    required String teacherName,
  }) async {
    state = const AsyncValue.loading();
    try {
      final result = await _svc.createEnrollment(
        courseId:       courseId,
        studentId:      studentId,
        teacherId:      teacherId,
        pricePerCourse: pricePerCourse,
        totalSessions:  totalSessions,
        courseTitle:    courseTitle,
        studentName:    studentName,
        teacherName:    teacherName,
      );
      state = const AsyncValue.data(null);
      return result;
    } catch (e, st) {
      state = AsyncValue.error(e, st);
      return null;
    }
  }

  /// Sau khi VNPay callback thành công → confirm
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
    state = const AsyncValue.loading();
    try {
      await _svc.confirmPayment(
        paymentId:          paymentId,
        enrollmentId:       enrollmentId,
        courseId:           courseId,
        teacherId:          teacherId,
        teacherName:        teacherName,
        courseTitle:        courseTitle,
        pricePerCourse:     pricePerCourse,
        totalSessions:      totalSessions,
        vnpayTxnRef:        vnpayTxnRef,
        vnpayTransactionNo: vnpayTransactionNo,
      );
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  /// Admin xác nhận đã chuyển khoản cho GV
  Future<void> markPayoutPaid(String payoutId, {String? note}) async {
    state = const AsyncValue.loading();
    try {
      await _svc.markPayoutPaid(payoutId, note: note);
      state = const AsyncValue.data(null);
    } catch (e, st) {
      state = AsyncValue.error(e, st);



    }
  }
}