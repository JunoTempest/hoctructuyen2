import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/entities/absence_entity.dart';

class AbsenceModel {
  const AbsenceModel({
    required this.id,
    required this.sessionId,
    required this.studentId,
    required this.teacherId,
    required this.courseTitle,
    required this.studentName,
    required this.reason,
    required this.status,
    required this.createdAt,
    this.sessionTime,
    this.reviewedAt,
  });

  final String    id;
  final String    sessionId;
  final String    studentId;
  final String    teacherId;
  final String    courseTitle;
  final String    studentName;
  final String    reason;
  final String    status; // 'pending' | 'approved' | 'rejected'
  final DateTime  createdAt;
  final DateTime? sessionTime;
  final DateTime? reviewedAt;

  factory AbsenceModel.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    DateTime? _ts(String key) {
      final v = d[key];
      return v is Timestamp ? v.toDate() : null;
    }

    return AbsenceModel(
      id:          doc.id,
      sessionId:   d['sessionId']   as String? ?? '',
      studentId:   d['studentId']   as String? ?? '',
      teacherId:   d['teacherId']   as String? ?? '',
      courseTitle: d['courseTitle'] as String? ?? '',
      studentName: d['studentName'] as String? ?? '',
      reason:      d['reason']      as String? ?? '',
      status:      d['status']      as String? ?? 'pending',
      createdAt:   _ts('createdAt') ?? DateTime.now(),
      sessionTime: _ts('sessionTime'),
      reviewedAt:  _ts('reviewedAt'),
    );
  }

  Map<String, dynamic> toFirestore() => {
    'sessionId':   sessionId,
    'studentId':   studentId,
    'teacherId':   teacherId,
    'courseTitle': courseTitle,
    'studentName': studentName,
    'reason':      reason,
    'status':      status,
    'createdAt':   FieldValue.serverTimestamp(),
    if (sessionTime != null)
      'sessionTime': Timestamp.fromDate(sessionTime!),
  };

  AbsenceEntity toEntity() => AbsenceEntity(
    id:          id,
    sessionId:   sessionId,
    studentId:   studentId,
    teacherId:   teacherId,
    courseTitle: courseTitle,
    studentName: studentName,
    reason:      reason,
    status:      _mapStatus(status),
    createdAt:   createdAt,
    sessionTime: sessionTime,
    reviewedAt:  reviewedAt,
  );

  static AbsenceStatus _mapStatus(String s) => switch (s) {
    'approved' => AbsenceStatus.approved,
    'rejected' => AbsenceStatus.rejected,
    _          => AbsenceStatus.pending,
  };
}
