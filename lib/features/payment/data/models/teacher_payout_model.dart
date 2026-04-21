// lib/features/payment/data/models/teacher_payout_model.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/teacher_payout_entity.dart';

class TeacherPayoutModel {
  const TeacherPayoutModel({
    required this.payoutId,
    required this.teacherId,
    required this.courseId,
    required this.enrollmentId,
    required this.milestone,
    required this.amount,
    required this.status,
    required this.dueAfterSession,
    required this.totalSessions,
    required this.createdAt,
    this.courseTitle,
    this.teacherName,
    this.paidAt,
    this.note,
  });

  final String payoutId, teacherId, courseId, enrollmentId, status;
  final int milestone, dueAfterSession, totalSessions;
  final double amount;
  final DateTime createdAt;
  final String? courseTitle, teacherName, note;
  final DateTime? paidAt;

  factory TeacherPayoutModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return TeacherPayoutModel(
      payoutId:         doc.id,
      teacherId:        d['teacherId']       as String,
      courseId:         d['courseId']        as String,
      enrollmentId:     d['enrollmentId']    as String,
      milestone:        d['milestone']       as int,
      amount:           (d['amount']         as num).toDouble(),
      status:           d['status']          as String? ?? 'pending',
      dueAfterSession:  d['dueAfterSession'] as int,
      totalSessions:    d['totalSessions']   as int,
      courseTitle:      d['courseTitle']     as String?,
      teacherName:      d['teacherName']     as String?,
      note:             d['note']            as String?,
      createdAt: d['createdAt'] is Timestamp
          ? (d['createdAt'] as Timestamp).toDate() : DateTime.now(),
      paidAt: d['paidAt'] is Timestamp
          ? (d['paidAt'] as Timestamp).toDate() : null,
    );
  }

  Map<String, dynamic> toFirestore() => {
    'teacherId':       teacherId,
    'courseId':        courseId,
    'enrollmentId':    enrollmentId,
    'milestone':       milestone,
    'amount':          amount,
    'status':          status,
    'dueAfterSession': dueAfterSession,
    'totalSessions':   totalSessions,
    if (courseTitle != null) 'courseTitle': courseTitle,
    if (teacherName != null) 'teacherName': teacherName,
    if (note    != null)     'note':        note,
    if (paidAt  != null)     'paidAt':      Timestamp.fromDate(paidAt!),
    'createdAt': FieldValue.serverTimestamp(),
  };

  TeacherPayoutEntity toEntity() => TeacherPayoutEntity(
    payoutId:         payoutId,
    teacherId:        teacherId,
    courseId:         courseId,
    enrollmentId:     enrollmentId,
    milestone:        milestone,
    amount:           amount,
    status:           PayoutStatusX.fromString(status),
    dueAfterSession:  dueAfterSession,
    totalSessions:    totalSessions,
    createdAt:        createdAt,
    courseTitle:      courseTitle,
    teacherName:      teacherName,
    paidAt:           paidAt,
    note:             note,
  );
}
