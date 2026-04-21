// lib/features/dashboard/domain/repositories/dashboard_repository.dart

import '../entities/dashboard_stats.dart';
import '../entities/notification_entity.dart';
import '../entities/session_summary.dart';

abstract interface class DashboardRepository {
  Future<List<SessionSummary>> getUpcomingSessions(
      String userId, bool isTeacher);

  Future<DashboardStats> getStats(String userId, bool isTeacher);

  Stream<List<NotificationEntity>> watchNotifications(String userId);

  Future<void> markAllNotificationsRead(String userId);

  Future<void> markNotificationRead(String notificationId);
}
