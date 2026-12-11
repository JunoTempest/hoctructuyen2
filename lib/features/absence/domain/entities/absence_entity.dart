// lib/features/absence/domain/entities/absence_entity.dart

enum AbsenceStatus { pending, approved, rejected }

class AbsenceEntity {
  const AbsenceEntity({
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

  final String id;
  final String sessionId;
  final String studentId;
  final String teacherId;
  final String courseTitle;
  final String studentName;
  final String reason;
  final AbsenceStatus status;
  final DateTime createdAt;
  final DateTime? sessionTime;
  final DateTime? reviewedAt;

  AbsenceEntity copyWith({AbsenceStatus? status, DateTime? reviewedAt}) =>
      AbsenceEntity(
        id:          id,
        sessionId:   sessionId,
        studentId:   studentId,
        teacherId:   teacherId,
        courseTitle: courseTitle,
        studentName: studentName,
        reason:      reason,
        status:      status      ?? this.status,
        createdAt:   createdAt,
        sessionTime: sessionTime,
        reviewedAt:  reviewedAt  ?? this.reviewedAt,
      );
}
