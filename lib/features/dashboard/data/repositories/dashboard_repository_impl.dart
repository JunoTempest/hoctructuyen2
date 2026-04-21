// lib/features/dashboard/data/repositories/dashboard_repository_impl.dart

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/dashboard_stats.dart';
import '../../domain/entities/notification_entity.dart';
import '../../domain/entities/session_summary.dart';
import '../../domain/repositories/dashboard_repository.dart';
import '../datasources/dashboard_remote_datasource.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  final DashboardRemoteDatasource _remote;
  const DashboardRepositoryImpl(this._remote);

  // ── Sessions ──────────────────────────────────────────────────
  @override
  Future<List<SessionSummary>> getUpcomingSessions(
      String userId, bool isTeacher) async {
    final raw = await _remote.fetchUpcomingSessions(userId, isTeacher);
    return raw.map(_mapSession).toList();
  }

  SessionSummary _mapSession(Map<String, dynamic> d) {
    final ts = d['startTime'];
    return SessionSummary(
      id: d['id'] as String,
      title: d['title'] as String? ?? 'Buổi học',
      status: d['status'] as String? ?? 'scheduled',
      startTime: ts is Timestamp ? ts.toDate() : null,
      agoraChannel: d['agoraChannel'] as String?,
    );
  }

  // ── Stats ─────────────────────────────────────────────────────
  @override
  Future<DashboardStats> getStats(String userId, bool isTeacher) async {
    final completed = await _remote.countCompletedSessions(userId, isTeacher);
    final courses = await _remote.countActiveCourses(userId, isTeacher);
    final students =
        isTeacher ? await _remote.countTotalStudents(userId) : null;
    return DashboardStats(
      completedSessions: completed,
      activeCourses: courses,
      totalStudents: students,
    );
  }

  // ── Notifications ─────────────────────────────────────────────
  @override
  Stream<List<NotificationEntity>> watchNotifications(String userId) {
    return _remote.streamNotifications(userId).map(
          (list) => list.map(_mapNotif).toList(),
        );
  }

  NotificationEntity _mapNotif(Map<String, dynamic> d) {
    final ts = d['createdAt'];
    return NotificationEntity(
      id: d['id'] as String,
      title: d['title'] as String? ?? '',
      body: d['body'] as String? ?? '',
      type: d['type'] as String? ?? '',
      read: d['read'] as bool? ?? false,
      createdAt: ts is Timestamp ? ts.toDate() : null,
    );
  }

  @override
  Future<void> markAllNotificationsRead(String userId) =>
      _remote.markAllRead(userId);

  @override
  Future<void> markNotificationRead(String notificationId) =>
      _remote.markOneRead(notificationId);
}
