import '../entities/course_entity.dart';
import '../entities/course_schedule_entity.dart';
import '../entities/enrollment_entity.dart';
import '../repositories/course_repository.dart';

class GetOpenCoursesUseCase {
  const GetOpenCoursesUseCase(this._repo);
  final CourseRepository _repo;
  Future<List<CourseEntity>> call({String? subject, String? teacherId}) =>
      _repo.getOpenCourses(subject: subject, teacherId: teacherId);
}

class GetCourseUseCase {
  const GetCourseUseCase(this._repo);
  final CourseRepository _repo;
  Future<CourseEntity> call(String courseId) => _repo.getCourse(courseId);
}

class CreateCourseUseCase {
  const CreateCourseUseCase(this._repo);
  final CourseRepository _repo;

  Future<CourseEntity> call({
    required String teacherId,
    required String title,
    required String description,
    required String subject,
    required int totalSessions,
    required double pricePerCourse,
    required List<CourseScheduleEntry> scheduleEntries,
    required DateTime startDate,
    required int maxStudents,
    String? level,
  }) {
    if (title.trim().isEmpty)     throw ArgumentError('Tên khóa học không được trống');
    if (totalSessions < 1)        throw ArgumentError('Phải có ít nhất 1 buổi');
    if (scheduleEntries.isEmpty)  throw ArgumentError('Phải chọn ít nhất 1 ngày học');
    // So sánh theo NGÀY (bỏ giờ/phút/giây) — startDate từ date picker luôn
    // là 00:00:00 của ngày được chọn, còn DateTime.now() có giờ hiện tại.
    // Nếu so trực tiếp, chọn đúng HÔM NAY cũng bị tính là "quá khứ" vì
    // 00:00:00 luôn nhỏ hơn giờ hiện tại trong ngày. Chỉ cấm từ hôm qua
    // trở về trước, cho phép bắt đầu từ chính ngày tạo khóa.
    final today = DateTime.now();
    final todayMidnight = DateTime(today.year, today.month, today.day);
    final startDateOnly = DateTime(startDate.year, startDate.month, startDate.day);
    if (startDateOnly.isBefore(todayMidnight)) {
      throw ArgumentError('Ngày bắt đầu không được ở trong quá khứ');
    }

    return _repo.createCourse(
      teacherId: teacherId, title: title.trim(),
      description: description.trim(), subject: subject,
      totalSessions: totalSessions, pricePerCourse: pricePerCourse,
      scheduleEntries: scheduleEntries, startDate: startDate,
      maxStudents: maxStudents, level: level,
    );
  }
}

class EnrollCourseUseCase {
  const EnrollCourseUseCase(this._repo);
  final CourseRepository _repo;

  Future<EnrollmentEntity> call({
    required String studentId,
    required String courseId,
  }) async {
    // Kiểm tra sớm để báo lỗi thân thiện ngay tại UI; việc chặn THẬT SỰ
    // (chống race condition) nằm trong transaction của enrollCourse ở
    // repository — nơi này chỉ là một lớp kiểm tra phụ, không phải nguồn
    // chân lý duy nhất.
    final existing = await _repo.getMyEnrollment(
        studentId: studentId, courseId: courseId);
    if (existing != null && (existing.isConfirmed || existing.isCompleted)) {
      throw Exception('Bạn đã đăng ký và thanh toán khóa học này rồi');
    }
    return _repo.enrollCourse(studentId: studentId, courseId: courseId);
  }
}

class ConfirmEnrollmentUseCase {
  const ConfirmEnrollmentUseCase(this._repo);
  final CourseRepository _repo;
  Future<EnrollmentEntity> call(String enrollmentId) =>
      _repo.confirmEnrollment(enrollmentId);
}

class CancelEnrollmentUseCase {
  const CancelEnrollmentUseCase(this._repo);
  final CourseRepository _repo;
  Future<EnrollmentEntity> call(String enrollmentId) =>
      _repo.cancelEnrollment(enrollmentId);
}

class WatchStudentEnrollmentsUseCase {
  const WatchStudentEnrollmentsUseCase(this._repo);
  final CourseRepository _repo;
  Stream<List<EnrollmentEntity>> call(String studentId) =>
      _repo.watchStudentEnrollments(studentId);
}