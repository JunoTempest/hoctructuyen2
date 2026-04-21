// lib/features/dashboard/domain/usecases/mark_notifications_read.dart

import '../repositories/dashboard_repository.dart';

class MarkNotificationsRead {
  final DashboardRepository _repo;
  const MarkNotificationsRead(this._repo);

  Future<void> markAll(String userId) => _repo.markAllNotificationsRead(userId);

  Future<void> markOne(String notificationId) =>
      _repo.markNotificationRead(notificationId);
}
