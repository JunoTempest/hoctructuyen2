// lib/features/absence/domain/repositories/absence_repository.dart

import '../entities/absence_entity.dart';

abstract interface class AbsenceRepository {
  /// Học sinh gửi đơn xin nghỉ cho 1 buổi học cụ thể.
  Future<AbsenceEntity> requestAbsence({
    required String sessionId,
    required String studentId,
    required String teacherId,
    required String courseTitle,
    required String studentName,
    required String reason,
    DateTime? sessionTime,
  });

  /// Giáo viên duyệt hoặc từ chối đơn xin nghỉ.
  Future<void> reviewAbsence({
    required String absenceId,
    required String studentId,
    required String courseTitle,
    required bool   approved,
  });

  /// Luồng đơn xin nghỉ pending dành cho giáo viên xem.
  Stream<List<AbsenceEntity>> watchPendingAbsences(String teacherId);

  /// Luồng đơn xin nghỉ của học sinh (tất cả trạng thái).
  Stream<List<AbsenceEntity>> watchStudentAbsences(String studentId);
}
