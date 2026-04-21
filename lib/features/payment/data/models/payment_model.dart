// lib/features/payment/data/models/payment_model.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/constants/app_enums.dart';
import '../../domain/entities/payment_entity.dart';

class PaymentModel {
  const PaymentModel({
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

  final String paymentId, courseId, studentId, enrollmentId, status;
  final double amount;
  final DateTime createdAt;
  final String? courseTitle, studentName, vnpayTxnRef, vnpayTransactionNo;
  final DateTime? paidAt;

  factory PaymentModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return PaymentModel(
      paymentId:          doc.id,
      courseId:           d['courseId']    as String,
      studentId:          d['studentId']   as String,
      enrollmentId:       d['enrollmentId'] as String,
      amount:             (d['amount']     as num).toDouble(),
      status:             d['status']      as String? ?? 'pending',
      courseTitle:        d['courseTitle'] as String?,
      studentName:        d['studentName'] as String?,
      vnpayTxnRef:        d['vnpayTxnRef'] as String?,
      vnpayTransactionNo: d['vnpayTransactionNo'] as String?,
      createdAt: d['createdAt'] is Timestamp
          ? (d['createdAt'] as Timestamp).toDate() : DateTime.now(),
      paidAt: d['paidAt'] is Timestamp
          ? (d['paidAt'] as Timestamp).toDate() : null,
    );
  }

  Map<String, dynamic> toFirestore() => {
    'courseId':           courseId,
    'studentId':          studentId,
    'enrollmentId':       enrollmentId,
    'amount':             amount,
    'status':             status,
    if (courseTitle != null)        'courseTitle':        courseTitle,
    if (studentName != null)        'studentName':        studentName,
    if (vnpayTxnRef != null)        'vnpayTxnRef':        vnpayTxnRef,
    if (vnpayTransactionNo != null) 'vnpayTransactionNo': vnpayTransactionNo,
    if (paidAt != null)             'paidAt':             Timestamp.fromDate(paidAt!),
    'createdAt': FieldValue.serverTimestamp(),
  };

  PaymentEntity toEntity() => PaymentEntity(
    paymentId:          paymentId,
    courseId:           courseId,
    studentId:          studentId,
    enrollmentId:       enrollmentId,
    amount:             amount,
    status:             PaymentStatusX.fromString(status),
    createdAt:          createdAt,
    courseTitle:        courseTitle,
    studentName:        studentName,
    vnpayTxnRef:        vnpayTxnRef,
    vnpayTransactionNo: vnpayTransactionNo,
    paidAt:             paidAt,
  );
}
