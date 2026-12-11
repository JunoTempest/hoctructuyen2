// lib/features/classroom/domain/repositories/classroom_repository.dart

import '../entities/whiteboard_stroke_entity.dart';

abstract interface class ClassroomRepository {
  Stream<List<WhiteboardStrokeEntity>> watchStrokes(String sessionId);
  Future<void> addStroke(WhiteboardStrokeEntity stroke);
  Future<void> clearBoard(String sessionId);
  Future<void> updateSessionStatus(String sessionId, String status);

  /// Kết thúc buổi học: set status = completed, kiểm tra học sinh có
  /// join không → nếu không → ghi thông báo studentAbsent cho giáo viên.
  Future<void> endSession({
    required String sessionId,
    required String teacherId,
    required String studentId,
    required String teacherName,
    required String studentName,
    required String courseTitle,
  });
}
