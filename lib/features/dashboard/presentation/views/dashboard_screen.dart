// lib/features/dashboard/presentation/views/dashboard_screen.dart
//
// FIX:
//   1. upcomingSessions lấy cả ongoing (không lọc sót)
//   2. Dùng endTime thay startTime-1h để filter → không mất buổi đang học
//   3. Bấm vào SessionCard → điều hướng sang SessionDetailScreen

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/constants/app_enums.dart';
import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/di/firebase_providers.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../ai_tutor/presentation/widgets/ai_tutor_banner.dart';
import '../../../settings/presentation/providers/settings_provider.dart';

part 'dashboard_screen.g.dart';

// ── Helper: filter buổi chưa kết thúc ────────────────────────
bool _sessionStillActive(Map<String, dynamic> s, DateTime now) {
  if (s['status'] == 'ongoing') return true;
  final endTs   = s['endTime'];
  final startTs = s['startTime'];
  if (endTs   is Timestamp) return endTs.toDate().isAfter(now);
  if (startTs is Timestamp) return startTs.toDate().isAfter(now.subtract(const Duration(hours: 2)));
  return false;
}

// Filter chặt: buổi ongoing hoặc endTime thực sự > now
// Không có fallback startTime để tránh lọt buổi đã qua
bool _courseSessionActive(Map<String, dynamic> s, DateTime now) {
  // Luôn check endTime trước — kể cả ongoing đã quá giờ vẫn phải lọc
  final endTs = s['endTime'];
  if (endTs is Timestamp) {
    final end = endTs.toDate();
    // Cho thêm 10 phút sau endTime để ongoing không biến mất đột ngột
    return end.isAfter(now.subtract(const Duration(minutes: 10)));
  }
  // Không có endTime: chỉ hiện nếu startTime < 2h trước (scheduled sắp tới)
  final startTs = s['startTime'];
  if (startTs is Timestamp) {
    final start = startTs.toDate();
    return start.isAfter(now.subtract(const Duration(hours: 2)));
  }
  return false;
}

void _sortSessions(List<Map<String, dynamic>> list) {
  list.sort((a, b) {
    // ongoing lên đầu
    final aLive = a['status'] == 'ongoing';
    final bLive = b['status'] == 'ongoing';
    if (aLive && !bLive) return -1;
    if (!aLive && bLive) return 1;
    final at = (a['startTime'] as Timestamp?)?.toDate() ?? DateTime(2099);
    final bt = (b['startTime'] as Timestamp?)?.toDate() ?? DateTime(2099);
    return at.compareTo(bt);
  });
}

// ── Provider: 5 buổi học khóa học sắp tới ────────────────────
@riverpod
Future<List<Map<String, dynamic>>> upcomingSessions(Ref ref) async {
  final user = ref.watch(authStateStreamProvider).value;
  if (user == null) return [];

  final db    = ref.read(firebaseFirestoreProvider);
  final field = user.isTeacher ? 'teacherId' : 'studentId';
  final now   = DateTime.now();

  final snap = await db
      .collection(FirestorePaths.sessions)
      .where(field, isEqualTo: user.id)
      .where('status', whereIn: ['scheduled', 'ongoing'])
      .where('type', isEqualTo: 'course')   // chỉ buổi thuộc khóa học
      .limit(30)
      .get();

  final list = snap.docs
      .map((d) => {'id': d.id, ...d.data()})
      .where((s) => _courseSessionActive(s, now))
      .toList();

  _sortSessions(list);
  // Enrich tên GV/HS nếu null (data cũ)
  final enriched = await Future.wait(list.take(5).map((s) => _enrichNames(s, db)));
  return enriched;
}

Future<Map<String, dynamic>> _enrichNames(
    Map<String, dynamic> s, dynamic db) async {
  final needTeacher = (s['teacherName'] as String?)?.isEmpty ?? true;
  final needStudent = (s['studentName'] as String?)?.isEmpty ?? true;
  if (!needTeacher && !needStudent) return s;
  final copy = Map<String, dynamic>.from(s);
  if (needTeacher && s['teacherId'] != null) {
    try {
      final snap = await db.collection('users').doc(s['teacherId']).get();
      copy['teacherName'] = snap.data()?['displayName'] as String? ?? '';
    } catch (_) {}
  }
  if (needStudent && s['studentId'] != null) {
    try {
      final snap = await db.collection('users').doc(s['studentId']).get();
      copy['studentName'] = snap.data()?['displayName'] as String? ?? '';
    } catch (_) {}
  }
  return copy;
}

// ── Provider: 1 phòng test mới nhất ──────────────────────────
@riverpod
Future<Map<String, dynamic>?> latestTestSession(Ref ref) async {
  final user = ref.watch(authStateStreamProvider).value;
  if (user == null) return null;

  final db    = ref.read(firebaseFirestoreProvider);
  final field = user.isTeacher ? 'teacherId' : 'studentId';
  final now   = DateTime.now();

  // Lấy tất cả scheduled/ongoing, lọc client-side để tìm buổi 1:1
  // (type=='single' hoặc không có courseId) — tránh bỏ sót session cũ không có field 'type'
  final snap = await db
      .collection(FirestorePaths.sessions)
      .where(field, isEqualTo: user.id)
      .where('status', whereIn: ['scheduled', 'ongoing'])
      .limit(40)
      .get();

  final list = snap.docs
      .map((d) => {'id': d.id, ...d.data()})
      .where((s) {
        final type     = s['type'] as String? ?? 'single';
        final courseId = s['courseId'] as String?;
        // Là phòng test nếu type='single' hoặc không có courseId
        final isSingle = type == 'single' || (courseId == null || courseId.isEmpty);
        return isSingle && _courseSessionActive(s, now);
      })
      .toList();

  if (list.isEmpty) return null;
  _sortSessions(list);
  return list.first; // chỉ lấy 1 cái gần nhất / đang diễn ra
}

// ── Provider: stats ───────────────────────────────────────────
@riverpod
Future<Map<String, int>> dashboardStats(Ref ref) async {
  final user = ref.watch(authStateStreamProvider).value;
  if (user == null) return {};
  final db    = ref.read(firebaseFirestoreProvider);
  final field = user.isTeacher ? 'teacherId' : 'studentId';

  final completedSnap = await db
      .collection(FirestorePaths.sessions)
      .where(field, isEqualTo: user.id)
      .where('status', isEqualTo: 'completed')
      .count()
      .get();

  if (user.isTeacher) {
    final coursesSnap = await db
        .collection(FirestorePaths.courses)
        .where('teacherId', isEqualTo: user.id)
        .where('status', isEqualTo: 'open')
        .count()
        .get();
    final studentsSnap = await db
        .collection(FirestorePaths.enrollments)
        .where('teacherId', isEqualTo: user.id)
        .where('status', isEqualTo: 'confirmed')
        .count()
        .get();
    return {
      'completedSessions': completedSnap.count ?? 0,
      'activeCourses':     coursesSnap.count    ?? 0,
      'totalStudents':     studentsSnap.count   ?? 0,
    };
  } else {
    final coursesSnap = await db
        .collection(FirestorePaths.enrollments)
        .where('studentId', isEqualTo: user.id)
        .where('status', isEqualTo: 'confirmed')
        .count()
        .get();
    return {
      'completedSessions': completedSnap.count ?? 0,
      'activeCourses':     coursesSnap.count   ?? 0,
    };
  }
}

// ── Provider: notifications (realtime stream) ─────────────────
@riverpod
Stream<List<Map<String, dynamic>>> userNotifications(Ref ref) {
  final user = ref.watch(authStateStreamProvider).value;
  if (user == null) return const Stream.empty();

  return ref
      .read(firebaseFirestoreProvider)
      .collection(FirestorePaths.notifications)
      .where('userId', isEqualTo: user.id)
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots()
      .map((snap) =>
          snap.docs.map((d) => {'id': d.id, ...d.data()}).toList());
}

// ── Provider: unread count ────────────────────────────────────
@riverpod
int unreadCount(Ref ref) {
  final async  = ref.watch(userNotificationsProvider);
  final notifs = async.asData?.value ?? [];
  return notifs.where((n) => n['read'] != true).length;
}

// ── Screen ────────────────────────────────────────────────────
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(authStateStreamProvider);
    return userAsync.when(
      loading: () => const Scaffold(
          body: Center(child: CircularProgressIndicator())),
      error: (e, _) =>
          Scaffold(body: Center(child: Text('Lỗi: $e'))),
      data: (user) {
        if (user == null)
          return const Scaffold(body: SizedBox.shrink());
        return Scaffold(
          body: RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(upcomingSessionsProvider);
              ref.invalidate(latestTestSessionProvider);
              ref.invalidate(dashboardStatsProvider);
            },
            child: CustomScrollView(slivers: [
              _DashAppBar(user: user),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverList(
                    delegate: SliverChildListDelegate([
                  const SizedBox(height: 16),
                  _GreetingCard(user: user),
                  const SizedBox(height: 16),
                  if (!user.isTeacher) const AiTutorBanner(),
                  if (!user.isTeacher) const SizedBox(height: 16),
                  _StatsRow(user: user),
                  const SizedBox(height: 24),
                  const Text('Buổi học sắp tới',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  _UpcomingSessionsList(user: user),
                  const SizedBox(height: 24),
                  _LatestTestSession(user: user),
                  const SizedBox(height: 24),
                  _QuickActions(user: user),
                ])),
              ),
            ]),
          ),
        );
      },
    );
  }
}

// ── AppBar ────────────────────────────────────────────────────
class _DashAppBar extends ConsumerWidget {
  const _DashAppBar({required this.user});
  final UserEntity user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(unreadCountProvider);
    return SliverAppBar(
      floating: true,
      snap: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      title: Row(children: [
        Text('EduApp',
            style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.primary)),
        const SizedBox(width: 8),
        Container(
          padding:
              const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: user.role.color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(user.role.label,
              style: TextStyle(
                  fontSize: 10,
                  color: user.role.color,
                  fontWeight: FontWeight.w700)),
        ),
      ]),
      actions: [
        Stack(clipBehavior: Clip.none, children: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => _showNotifications(context, ref),
          ),
          if (unread > 0)
            Positioned(
              top: 6,
              right: 6,
              child: Container(
                width: 16,
                height: 16,
                decoration: const BoxDecoration(
                    color: AppColors.error, shape: BoxShape.circle),
                child: Center(
                  child: Text(
                    unread > 9 ? '9+' : '$unread',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
        ]),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: GestureDetector(
            onTap: () => context.go(AppRoutes.profile),
            child: CircleAvatar(
              radius: 17,
              backgroundColor:
                  user.role.color.withValues(alpha: 0.15),
              backgroundImage: user.photoUrl != null
                  ? NetworkImage(user.photoUrl!)
                  : null,
              child: user.photoUrl == null
                  ? Text(user.initials,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: user.role.color))
                  : null,
            ),
          ),
        ),
      ],
    );
  }

  void _showNotifications(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => ProviderScope(
        child: _NotificationsSheet(user: user),
      ),
    );
  }
}

// ── Notifications sheet ───────────────────────────────────────
class _NotificationsSheet extends ConsumerWidget {
  const _NotificationsSheet({required this.user});
  final UserEntity user;

  static const _typeToKey = {
    'accountActivated': 'accountActivated',
    'courseApproved':   'courseApproved',
    'classReminder':    'classReminder',
    'studentAbsent':    'studentAbsent',
    'absenceApproval':  'absenceApproval',
    'newEnrollment':    'newEnrollment',
    'paymentReceived':  'paymentReceived',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifsAsync = ref.watch(userNotificationsProvider);
    final prefs       = ref.watch(notifPrefsProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, ctrl) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
          child: Row(children: [
            Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                  color: AppColors.textSub.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2)),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
          child: Row(children: [
            const Text('Thông báo',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.w700)),
            const Spacer(),
            TextButton(
              onPressed: () => _markAllRead(ref),
              child: const Text('Đọc tất cả',
                  style: TextStyle(
                      fontSize: 12, color: AppColors.primary)),
            ),
          ]),
        ),
        const Divider(height: 1),
        Expanded(
          child: notifsAsync.when(
            loading: () =>
                const Center(child: CircularProgressIndicator()),
            error: (e, _) =>
                Center(child: Text('Lỗi: $e')),
            data: (all) {
              final filtered = all.where((n) {
                final type = n['type'] as String? ?? '';
                final key  = _typeToKey[type];
                if (key == null) return true;
                return prefs[key] ?? true;
              }).toList();

              if (filtered.isEmpty) {
                return Center(
                  child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                    const Icon(Icons.notifications_off_outlined,
                        size: 48, color: AppColors.textSub),
                    const SizedBox(height: 12),
                    const Text('Không có thông báo nào',
                        style:
                            TextStyle(color: AppColors.textSub)),
                  ]),
                );
              }

              return ListView.separated(
                controller: ctrl,
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: filtered.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, indent: 68),
                itemBuilder: (_, i) =>
                    _NotifTile(notif: filtered[i], ref: ref),
              );
            },
          ),
        ),
      ]),
    );
  }

  void _markAllRead(WidgetRef ref) {
    final db    = ref.read(firebaseFirestoreProvider);
    final async = ref.read(userNotificationsProvider);
    final all   = async.asData?.value ?? [];
    final batch = db.batch();
    for (final n in all.where((n) => n['read'] != true)) {
      batch.update(
          db
              .collection(FirestorePaths.notifications)
              .doc(n['id'] as String),
          {'read': true});
    }
    batch.commit();
  }
}

class _NotifTile extends StatelessWidget {
  const _NotifTile({required this.notif, required this.ref});
  final Map<String, dynamic> notif;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final title  = notif['title']  as String? ?? '';
    final body   = notif['body']   as String? ?? '';
    final read   = notif['read']   as bool?   ?? false;
    final ts     = notif['createdAt'];
    final date   = ts is Timestamp
        ? DateFormat('HH:mm  dd/MM').format(ts.toDate())
        : '';
    final type   = notif['type'] as String? ?? '';
    final icon   = _iconFor(type);
    final color  = _colorFor(type);

    return InkWell(
      onTap: () {
        if (!read) {
          ref
              .read(firebaseFirestoreProvider)
              .collection(FirestorePaths.notifications)
              .doc(notif['id'] as String)
              .update({'read': true});
        }
      },
      child: Container(
        color: read
            ? Colors.transparent
            : AppColors.primary.withValues(alpha: 0.05),
        padding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
              Row(children: [
                Expanded(
                  child: Text(title,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: read
                              ? FontWeight.w500
                              : FontWeight.w700)),
                ),
                if (!read)
                  Container(
                    width: 8, height: 8,
                    decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle),
                  ),
              ]),
              if (body.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(body,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textSub),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ],
              const SizedBox(height: 4),
              Text(date,
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textSub)),
            ]),
          ),
        ]),
      ),
    );
  }

  IconData _iconFor(String type) => switch (type) {
        'accountActivated' => Icons.verified_user_outlined,
        'courseApproved'   => Icons.school_outlined,
        'classReminder'    => Icons.alarm_outlined,
        'studentAbsent'    => Icons.person_off_outlined,
        'newEnrollment'    => Icons.person_add_outlined,
        'paymentReceived'  => Icons.payments_outlined,
        _                  => Icons.notifications_outlined,
      };

  Color _colorFor(String type) => switch (type) {
        'paymentReceived'  => AppColors.success,
        'classReminder'    => AppColors.warning,
        'accountActivated' => AppColors.info,
        _                  => AppColors.primary,
      };
}

// ── Greeting card ─────────────────────────────────────────────
class _GreetingCard extends StatelessWidget {
  const _GreetingCard({required this.user});
  final UserEntity user;

  @override
  Widget build(BuildContext context) {
    final hour     = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Chào buổi sáng'
        : hour < 18
            ? 'Chào buổi chiều'
            : 'Chào buổi tối';
    final emoji =
        hour < 12 ? '🌤️' : hour < 18 ? '☀️' : '🌙';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary,
            AppColors.primary.withValues(alpha: 0.7)
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(children: [
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            Text('$greeting $emoji',
                style: const TextStyle(
                    fontSize: 13, color: Colors.white70)),
            const SizedBox(height: 4),
            Text(user.displayName,
                style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white),
                maxLines: 1,
                overflow: TextOverflow.ellipsis),
          ]),
        ),
        const Text('🎓', style: TextStyle(fontSize: 40)),
      ]),
    );
  }
}

// ── Stats row ─────────────────────────────────────────────────
class _StatsRow extends ConsumerWidget {
  const _StatsRow({required this.user});
  final UserEntity user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(dashboardStatsProvider);
    return statsAsync.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, __) => const SizedBox.shrink(),
      data: (stats) {
        final items = <_StatItem>[
          _StatItem(
            Icons.video_call_outlined,
            '${stats['completedSessions'] ?? 0}',
            user.isTeacher ? 'Đã dạy' : 'Đã học',
            AppColors.primary,
          ),
          _StatItem(
            Icons.menu_book_outlined,
            '${stats['activeCourses'] ?? 0}',
            'Khoá học',
            AppColors.success,
          ),
          if (user.isTeacher)
            _StatItem(
              Icons.people_outline,
              '${stats['totalStudents'] ?? 0}',
              'Học sinh',
              AppColors.info,
            ),
        ];
        return Row(
          children: items
              .map((s) => Expanded(
                    child: Container(
                      margin: const EdgeInsets.only(right: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: s.color.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: s.color.withValues(alpha: 0.2)),
                      ),
                      child: Column(children: [
                        Icon(s.icon, color: s.color, size: 22),
                        const SizedBox(height: 6),
                        Text(s.value,
                            style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: s.color)),
                        Text(s.label,
                            style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.textSub),
                            textAlign: TextAlign.center),
                      ]),
                    ),
                  ))
              .toList(),
        );
      },
    );
  }
}

class _StatItem {
  const _StatItem(this.icon, this.value, this.label, this.color);
  final IconData icon;
  final String value, label;
  final Color color;
}

// ── Upcoming sessions list ────────────────────────────────────
class _UpcomingSessionsList extends ConsumerWidget {
  const _UpcomingSessionsList({required this.user});
  final UserEntity user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(upcomingSessionsProvider);
    return async.when(
      loading: () => const SizedBox(
          height: 60,
          child: Center(child: CircularProgressIndicator())),
      error: (e, _) => Text('Lỗi: $e'),
      data: (sessions) {
        if (sessions.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(children: [
              Icon(Icons.calendar_today_outlined,
                  color: AppColors.textSub, size: 20),
              SizedBox(width: 10),
              Text('Không có buổi học nào sắp tới',
                  style: TextStyle(
                      color: AppColors.textSub, fontSize: 13)),
            ]),
          );
        }
        return Column(
          children: sessions
              .map((s) =>
                  _SessionCard(session: s, isTeacher: user.isTeacher))
              .toList(),
        );
      },
    );
  }
}

// ── Session card (with tap → detail) ─────────────────────────
class _SessionCard extends StatelessWidget {
  const _SessionCard(
      {required this.session, required this.isTeacher});
  final Map<String, dynamic> session;
  final bool isTeacher;

  @override
  Widget build(BuildContext context) {
    final df      = DateFormat('HH:mm  dd/MM');
    final start   = session['startTime'] is Timestamp
        ? (session['startTime'] as Timestamp).toDate()
        : null;
    final channel     = session['agoraChannel'] as String?;
    final studentName = session['studentName'] as String? ?? '';
    final teacherName = session['teacherName'] as String? ?? '';
    final subjectName = session['subjectName'] as String? ?? '';
    // GV thấy: tên học viên · môn học; HS thấy: tên giáo viên · môn học
    final otherName = isTeacher ? studentName : teacherName;
    final titleParts = [
      if (otherName.isNotEmpty) otherName,
      if (subjectName.isNotEmpty) subjectName,
    ];
    final title = titleParts.isNotEmpty
        ? titleParts.join(' · ')
        : (session['title'] as String? ?? 'Buổi học');
    final status  = SessionStatusX.fromString(
        session['status'] as String? ?? 'scheduled');
    final isLive  = status == SessionStatus.ongoing;

    final now = DateTime.now();
    final endTs = session['endTime'];
    final end   = endTs is Timestamp ? endTs.toDate() : null;

    // Có thể vào lớp: trong vòng 30' trước giờ bắt đầu đến hết giờ
    final canEnter = channel != null &&
        start != null &&
        now.isAfter(start.subtract(const Duration(minutes: 30))) &&
        (end == null || now.isBefore(end.add(const Duration(minutes: 10)))) &&
        status != SessionStatus.completed &&
        status != SessionStatus.cancelled;
    // Đã đến giờ học (>= startTime)
    final hasStarted = start != null && now.isAfter(start);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: canEnter
            ? AppColors.error.withValues(alpha: 0.06)
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: canEnter
              ? AppColors.error.withValues(alpha: 0.3)
              : Theme.of(context).dividerColor,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push(
          AppRoutes.sessionDetailPath(session['id'] as String),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(
                color: (canEnter ? AppColors.error : AppColors.primary)
                    .withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                canEnter
                    ? Icons.radio_button_checked
                    : Icons.video_call_outlined,
                color: canEnter ? AppColors.error : AppColors.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tiêu đề
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  // Giờ luôn hiện
                  Text(
                    start != null ? df.format(start) : '--',
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textSub),
                  ),
                  const SizedBox(height: 6),
                  // Nút vào lớp — nằm trên, full width
                  if (canEnter) ...[
                    const SizedBox(height: 6),
                    SizedBox(
                      width: double.infinity,
                      height: 30,
                      child: ElevatedButton.icon(
                        onPressed: () => context.push(
                          AppRoutes.classroomPath(session['id'] as String),
                          extra: {
                            'channelName': channel,
                            'title':       title,
                            'startTime':   start,
                            'isTeacher':   isTeacher,
                          },
                        ),
                        icon: Icon(
                          isLive ? Icons.radio_button_checked : Icons.video_call_outlined,
                          size: 13,
                        ),
                        label: Text(isLive ? 'Vào ngay' : 'Vào lớp',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.error,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6)),
                        ),
                      ),
                    ),
                  ],
                  // Hàng countdown + chi tiết
                  Row(children: [
                    Text(
                      _timeLabel(start, hasStarted, isLive),
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: isLive
                              ? AppColors.error
                              : hasStarted
                                  ? AppColors.warning
                                  : AppColors.textSub),
                    ),
                    const Spacer(),
                    const Text('Chi tiết →',
                        style: TextStyle(fontSize: 10, color: AppColors.primary)),
                  ]),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }

  String _timeLabel(DateTime? start, bool hasStarted, bool isLive) {
    if (start == null) return '--';
    if (isLive) return 'Đang diễn ra';
    if (hasStarted) return 'Đang bắt đầu';
    final diff = start.difference(DateTime.now());
    if (diff.inDays  > 0) return 'Còn ${diff.inDays} ngày';
    if (diff.inHours > 0) {
      final h = diff.inHours;
      final m = diff.inMinutes % 60;
      return m > 0 ? 'Còn ${h}h ${m}p' : 'Còn ${h}h';
    }
    if (diff.inMinutes > 0) return 'Còn ${diff.inMinutes} phút';
    return 'Đang bắt đầu';
  }
}

// ── Latest test session ───────────────────────────────────────
class _LatestTestSession extends ConsumerWidget {
  const _LatestTestSession({required this.user});
  final UserEntity user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(latestTestSessionProvider);

    return async.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (session) {
        if (session == null) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Phòng test',
                style: TextStyle(
                    fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            _SessionCard(session: session, isTeacher: user.isTeacher),
          ],
        );
      },
    );
  }
}

// ── Quick actions ─────────────────────────────────────────────
class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.user});
  final UserEntity user;

  @override
  Widget build(BuildContext context) {
    final items = user.isTeacher
        ? <_QAItem>[
            _QAItem(Icons.menu_book_outlined, 'Khoá học',
                AppColors.success,
                () => context.go(AppRoutes.teacherCourses)),
            _QAItem(Icons.history_outlined, 'Lịch sử dạy',
                AppColors.info, () => context.go(AppRoutes.history)),
            _QAItem(Icons.person_outline, 'Hồ sơ',
                AppColors.secondary,
                () => context.go(AppRoutes.profile)),
            _QAItem(Icons.settings_outlined, 'Cài đặt',
                AppColors.textSecondary,
                () => context.go(AppRoutes.settings)),
          ]
        : <_QAItem>[
            _QAItem(Icons.explore_outlined, 'Tìm khoá học',
                AppColors.success,
                () => context.go(AppRoutes.courses)),
            _QAItem(Icons.history_outlined, 'Lịch sử học',
                AppColors.info, () => context.go(AppRoutes.history)),
            _QAItem(Icons.person_outline, 'Hồ sơ',
                AppColors.secondary,
                () => context.go(AppRoutes.profile)),
            _QAItem(Icons.settings_outlined, 'Cài đặt',
                AppColors.textSecondary,
                () => context.go(AppRoutes.settings)),
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Truy cập nhanh',
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          children: items
              .map((item) => GestureDetector(
                    onTap: item.onTap,
                    child: Column(children: [
                      Container(
                        width: 52, height: 52,
                        decoration: BoxDecoration(
                          color: item.color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(item.icon,
                            color: item.color, size: 24),
                      ),
                      const SizedBox(height: 6),
                      Text(item.label,
                          style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary),
                          textAlign: TextAlign.center,
                          maxLines: 2),
                    ]),
                  ))
              .toList(),
        ),
      ],
    );
  }
}

class _QAItem {
  const _QAItem(this.icon, this.label, this.color, this.onTap);
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
}
