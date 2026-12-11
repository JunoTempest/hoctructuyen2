// lib/features/payment/domain/repositories/payment_repository.dart
import '../entities/enrollment_request.dart';
import '../entities/payment_entity.dart';
import '../entities/teacher_payout_entity.dart';

abstract class PaymentRepository {
  Stream<List<PaymentEntity>>       watchStudentPayments(String studentId);
  Stream<List<TeacherPayoutEntity>> watchTeacherPayouts(String teacherId);
  Stream<List<TeacherPayoutEntity>> watchPendingPayouts();
  Stream<List<PaymentEntity>>       watchAllPayments();
  Stream<String>                    watchPaymentStatus(String paymentId);

  Future<({String enrollmentId, String paymentId})> createEnrollment(EnrollmentRequest request);
  Future<void> confirmPayment(ConfirmPaymentRequest request);
  Future<void> onSessionCompleted(SessionCompletedRequest request);
  Future<void> markPayoutPaid(String payoutId, {String? note});
  Future<String> getPaymentStatus(String paymentId);

  // FIX: thêm cancelPendingEnrollment — dùng khi user đóng PaymentScreen
  Future<void> cancelPendingEnrollment({
    required String enrollmentId,
    required String paymentId,
    required String courseId,
  });
}