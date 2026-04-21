// lib/features/dashboard/domain/entities/dashboard_stats.dart

class DashboardStats {
  final int completedSessions;
  final int activeCourses;
  final int? totalStudents; // chỉ dành cho teacher

  const DashboardStats({
    required this.completedSessions,
    required this.activeCourses,
    this.totalStudents,
  });
}
