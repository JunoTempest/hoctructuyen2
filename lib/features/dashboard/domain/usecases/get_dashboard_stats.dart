// lib/features/dashboard/domain/usecases/get_dashboard_stats.dart

import '../entities/dashboard_stats.dart';
import '../repositories/dashboard_repository.dart';

class GetDashboardStats {
  final DashboardRepository _repo;
  const GetDashboardStats(this._repo);

  Future<DashboardStats> call(String userId, bool isTeacher) =>
      _repo.getStats(userId, isTeacher);
}
