import '../entities/absence_entity.dart';
import '../repositories/absence_repository.dart';

class RequestAbsenceUseCase {
  const RequestAbsenceUseCase(this._repo);
  final AbsenceRepository _repo;

  Future<AbsenceEntity> call({
    required String sessionId,
    required String studentId,
    required String teacherId,
    required String courseTitle,
    required String studentName,
    required String reason,
    DateTime? sessionTime,
  }) =>
      _repo.requestAbsence(
        sessionId:   sessionId,
        studentId:   studentId,
        teacherId:   teacherId,
        courseTitle: courseTitle,
        studentName: studentName,
        reason:      reason,
        sessionTime: sessionTime,
      );
}

class ReviewAbsenceUseCase {
  const ReviewAbsenceUseCase(this._repo);
  final AbsenceRepository _repo;

  Future<void> call({
    required String absenceId,
    required String studentId,
    required String courseTitle,
    required bool   approved,
  }) =>
      _repo.reviewAbsence(
        absenceId:   absenceId,
        studentId:   studentId,
        courseTitle: courseTitle,
        approved:    approved,
      );
}

class WatchPendingAbsencesUseCase {
  const WatchPendingAbsencesUseCase(this._repo);
  final AbsenceRepository _repo;
  Stream<List<AbsenceEntity>> call(String teacherId) =>
      _repo.watchPendingAbsences(teacherId);
}

class WatchStudentAbsencesUseCase {
  const WatchStudentAbsencesUseCase(this._repo);
  final AbsenceRepository _repo;
  Stream<List<AbsenceEntity>> call(String studentId) =>
      _repo.watchStudentAbsences(studentId);
}
