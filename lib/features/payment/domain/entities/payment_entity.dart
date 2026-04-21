// lib/features/payment/domain/entities/payment_entity.dart

import '../../../../core/constants/app_enums.dart';

/// Lịch sử thanh toán của học sinh khi mua khóa học
class PaymentEntity {
  const PaymentEntity({
    required this.paymentId,
    required this.courseId,
    required this.studentId,
    required this.enrollmentId,
    required this.amount,
    required this.status,
    required this.createdAt,
    this.courseTitle,
    this.studentName,
    this.vnpayTxnRef,
    this.vnpayTransactionNo,
    this.paidAt,
  });

  final String paymentId;
  final String courseId;
  final String studentId;
  final String enrollmentId;
  final double amount;
  final PaymentStatus status;
  final DateTime createdAt;
  final String? courseTitle;
  final String? studentName;
  final String? vnpayTxnRef;        // mã tham chiếu VNPay
  final String? vnpayTransactionNo; // mã giao dịch VNPay
  final DateTime? paidAt;

  bool get isPaid => status == PaymentStatus.completed;

  String get formattedAmount {
    final n = amount.toInt();
    return '${n.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ';
  }
}
