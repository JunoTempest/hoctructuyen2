// lib/features/dashboard/presentation/providers/dashboard_provider.dart

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/di/firebase_providers.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/datasources/dashboard_remote_datasource.dart';
import '../../data/repositories/dashboard_repository_impl.dart';
import '../../domain/entities/dashboard_stats.dart';
import '../../domain/entities/notification_entity.dart';
import '../../domain/entities/session_summary.dart';
import '../../domain/repositories/dashboard_repository.dart';
import '../../domain/usecases/get_dashboard_stats.dart';
import '../../domain/usecases/get_upcoming_sessions.dart';
import '../../domain/usecases/mark_notifications_read.dart';

part 'dashboard_provider.g.dart';

// ── DI: wiring datasource → repo → usecase ───────────────────
@riverpod
DashboardRemoteDatasource dashboardRemoteDatasource(Ref ref) =>
    DashboardRemoteDatasource(ref.read(firebaseFirestoreProvider));

@riverpod
DashboardRepository dashboardRepository(Ref ref) => DashboardRepositoryImpl(
      ref.read(dashboardRemoteDatasourceProvider),
    );

@riverpod
GetUpcomingSessions getUpcomingSessions(Ref ref) =>
    GetUpcomingSessions(ref.read(dashboardRepositoryProvider));

@riverpod
GetDashboardStats getDashboardStats(Ref ref) =>
    GetDashboardStats(ref.read(dashboardRepositoryProvider));

@riverpod
MarkNotificationsRead markNotificationsRead(Ref ref) =>
    MarkNotificationsRead(ref.read(dashboardRepositoryProvider));

// ── State providers ───────────────────────────────────────────
@riverpod
Future<List<SessionSummary>> upcomingSessions(Ref ref) async {
  final user = ref.watch(authStateStreamProvider).value;
  if (user == null) return [];
  return ref
      .read(getUpcomingSessionsProvider)
      .call(user.id, user.isTeacher);
}

@riverpod
Future<DashboardStats> dashboardStats(Ref ref) async {
  final user = ref.watch(authStateStreamProvider).value;
  if (user == null) return const DashboardStats(completedSessions: 0, activeCourses: 0);
  return ref
      .read(getDashboardStatsProvider)
      .call(user.id, user.isTeacher);
}

@riverpod
Stream<List<NotificationEntity>> userNotifications(Ref ref) {
  final user = ref.watch(authStateStreamProvider).value;
  if (user == null) return const Stream.empty();
  return ref.read(dashboardRepositoryProvider).watchNotifications(user.id);
}

@riverpod
int unreadCount(Ref ref) {
  final notifs = ref.watch(userNotificationsProvider).asData?.value ?? [];
  return notifs.where((n) => !n.read).length;
}
