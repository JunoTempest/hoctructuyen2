// lib/features/dashboard/domain/usecases/get_upcoming_sessions.dart

import '../entities/session_summary.dart';
import '../repositories/dashboard_repository.dart';

class GetUpcomingSessions {
  final DashboardRepository _repo;
  const GetUpcomingSessions(this._repo);

  /// Trả về tối đa 5 buổi học sắp tới (chưa kết thúc).
  /// Logic lọc & sort nằm ở đây, không phải trong provider hay datasource.
  Future<List<SessionSummary>> call(String userId, bool isTeacher) async {
    final sessions = await _repo.getUpcomingSessions(userId, isTeacher);

    final now = DateTime.now();
    final filtered = sessions.where((s) {
      if (s.startTime == null) return false;
      return s.startTime!.isAfter(now.subtract(const Duration(hours: 1)));
    }).toList()
      ..sort((a, b) => a.startTime!.compareTo(b.startTime!));

    return filtered.take(5).toList();
  }
}
