// lib/features/classroom/domain/usecases/classroom_usecases.dart

import '../entities/whiteboard_stroke_entity.dart';
import '../repositories/classroom_repository.dart';

class WatchStrokesUseCase {
  const WatchStrokesUseCase(this._repo);
  final ClassroomRepository _repo;
  Stream<List<WhiteboardStrokeEntity>> call(String sessionId) =>
      _repo.watchStrokes(sessionId);
}

class AddStrokeUseCase {
  const AddStrokeUseCase(this._repo);
  final ClassroomRepository _repo;
  Future<void> call(WhiteboardStrokeEntity stroke) => _repo.addStroke(stroke);
}

class ClearBoardUseCase {
  const ClearBoardUseCase(this._repo);
  final ClassroomRepository _repo;
  Future<void> call(String sessionId) => _repo.clearBoard(sessionId);
}

class UpdateSessionStatusUseCase {
  const UpdateSessionStatusUseCase(this._repo);
  final ClassroomRepository _repo;
  Future<void> call(String sessionId, String status) =>
      _repo.updateSessionStatus(sessionId, status);
}

/// Kết thúc buổi học và kiểm tra vắng mặt.
/// Thay thế trực tiếp _safeUpdateStatus trong AgoraNotifier khi GV end session.
class EndSessionUseCase {
  const EndSessionUseCase(this._repo);
  final ClassroomRepository _repo;

  Future<void> call({
    required String sessionId,
    required String teacherId,
    required String studentId,
    required String teacherName,
    required String studentName,
    required String courseTitle,
  }) =>
      _repo.endSession(
        sessionId:   sessionId,
        teacherId:   teacherId,
        studentId:   studentId,
        teacherName: teacherName,
        studentName: studentName,
        courseTitle: courseTitle,
      );
}
