// lib/features/courses/presentation/views/course_sessions_screen.dart
//
// Màn hình list buổi học của 1 khoá học (bấm vào khoá học từ TeacherCoursesScreen).
// GV thấy: tất cả buổi (đã dạy + chưa dạy), thêm tài liệu, vào lớp trước 30'.
// HS thấy: tương tự nhưng không thêm tài liệu.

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
import '../../../auth/presentation/providers/auth_provider.dart';

part 'course_sessions_screen.g.dart';

// ── Provider ──────────────────────────────────────────────────
@riverpod
Future<List<Map<String, dynamic>>> courseSessions(Ref ref, String courseId) async {
  final db   = ref.read(firebaseFirestoreProvider);
  final snap = await db
      .collection(FirestorePaths.sessions)
      .where('courseId', isEqualTo: courseId)
      .get();
  final list = snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
  list.sort((a, b) {
    final at = a['startTime'];
    final bt = b['startTime'];
    if (at == null && bt == null) return 0;
    if (at == null) return 1;
    if (bt == null) return -1;
    return (at as dynamic).toDate().compareTo((bt as dynamic).toDate());
  });
  return list;
}

// ── Screen ────────────────────────────────────────────────────
class CourseSessionsScreen extends ConsumerWidget {
  const CourseSessionsScreen({
    super.key,
    required this.courseId,
    required this.courseTitle,
  });
  final String courseId;
  final String courseTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user     = ref.watch(authStateStreamProvider).value;
    final isTeacher = user?.isTeacher ?? false;
    final async    = ref.watch(courseSessionsProvider(courseId));

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Buổi học', style: TextStyle(fontSize: 16)),
          Text(courseTitle,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
              maxLines: 1, overflow: TextOverflow.ellipsis),
        ]),
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error:   (e, _) => Center(child: Text('Lỗi: $e')),
        data:    (sessions) {
          if (sessions.isEmpty) {
            return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.event_note_outlined, size: 64, color: Colors.grey[300]),
              const SizedBox(height: 16),
              const Text('Chưa có buổi học nào được lên lịch',
                  style: TextStyle(color: AppColors.textSub, fontSize: 15)),
              const SizedBox(height: 8),
              const Text('Admin sẽ tạo lịch sau khi khoá học được duyệt',
                  style: TextStyle(color: AppColors.textSub, fontSize: 12)),
            ]));
          }

          final done    = sessions.where((s) => s['status'] == 'completed').length;
          final total   = sessions.length;

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(courseSessionsProvider(courseId)),
            child: Column(children: [
              // Progress bar
              _ProgressHeader(done: done, total: total, courseId: courseId),
              // List
              Expanded(child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                itemCount: sessions.length,
                itemBuilder: (_, i) => _SessionTile(
                  session:    sessions[i],
                  index:      i + 1,
                  total:      total,
                  isTeacher:  isTeacher,
                  courseId:   courseId,
                ),
              )),
            ]),
          );
        },
      ),
    );
  }
}

// ── Progress header ───────────────────────────────────────────
class _ProgressHeader extends ConsumerWidget {
  const _ProgressHeader({required this.done, required this.total,
      required this.courseId});
  final int done, total;
  final String courseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pct = total > 0 ? done / total : 0.0;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: const Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('Tiến độ khoá học',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
          Text('$done / $total buổi',
              style: const TextStyle(fontWeight: FontWeight.w700,
                  color: AppColors.primary, fontSize: 14)),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct.clamp(0.0, 1.0),
            backgroundColor: Colors.grey[200],
            valueColor: const AlwaysStoppedAnimation(AppColors.primary),
            minHeight: 8,
          ),
        ),
        const SizedBox(height: 6),
        Text('${(pct * 100).toInt()}% hoàn thành',
            style: const TextStyle(fontSize: 11, color: AppColors.textSub)),
      ]),
    );
  }
}

// ── Session tile ──────────────────────────────────────────────
class _SessionTile extends ConsumerStatefulWidget {
  const _SessionTile({
    required this.session, required this.index,
    required this.total,   required this.isTeacher,
    required this.courseId,
  });
  final Map<String, dynamic> session;
  final int index, total;
  final bool isTeacher;
  final String courseId;
  @override ConsumerState<_SessionTile> createState() => _SessionTileState();
}

class _SessionTileState extends ConsumerState<_SessionTile> {
  Map<String, dynamic> get session => widget.session;
  int get index => widget.index;
  int get total => widget.total;
  bool get isTeacher => widget.isTeacher;
  String get courseId => widget.courseId;

  @override
  Widget build(BuildContext context) {
    final df     = DateFormat('HH:mm  dd/MM/yyyy');
    final start  = session['startTime'] is Timestamp
        ? (session['startTime'] as Timestamp).toDate() : null;
    final status = SessionStatusX.fromString(session['status'] as String? ?? 'scheduled');
    final title  = session['title'] as String? ?? 'Buổi $index';
    final channel = session['agoraChannel'] as String?;

    // Có thể vào lớp nếu: scheduled/ongoing && trong vòng 30' trước giờ học
    final now       = DateTime.now();
    final canEnter  = start != null &&
        now.isAfter(start.subtract(const Duration(minutes: 30))) &&
        status != SessionStatus.completed &&
        status != SessionStatus.cancelled &&
        channel != null;

    final isLive = status == SessionStatus.ongoing;

    Color statusColor;
    IconData statusIcon;
    switch (status) {
      case SessionStatus.completed:
        statusColor = AppColors.success;
        statusIcon  = Icons.check_circle_outline;
      case SessionStatus.ongoing:
        statusColor = AppColors.error;
        statusIcon  = Icons.radio_button_checked;
      case SessionStatus.cancelled:
        statusColor = AppColors.textSub;
        statusIcon  = Icons.cancel_outlined;
      default:
        statusColor = AppColors.primary;
        statusIcon  = Icons.schedule_outlined;
    }

    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push(
          AppRoutes.sessionDetailPath(session['id'] as String),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            // Index circle
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Center(child: isLive
                  ? Icon(Icons.radio_button_checked,
                      color: statusColor, size: 20)
                  : Text('$index',
                      style: TextStyle(color: statusColor,
                          fontWeight: FontWeight.w800, fontSize: 15))),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 3),
                Text(start != null ? df.format(start) : 'Chưa có lịch',
                    style: const TextStyle(fontSize: 12, color: AppColors.textSub)),
              ],
            )),
            // Status + action
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(statusIcon, color: statusColor, size: 14),
                const SizedBox(width: 4),
                Text(status.label, style: TextStyle(
                    color: statusColor, fontSize: 11, fontWeight: FontWeight.w600)),
              ]),
              const SizedBox(height: 6),
              if (canEnter)
                SizedBox(
                  height: 30,
                  child: ElevatedButton(
                    onPressed: () => context.push(
                      AppRoutes.classroomPath(session['id'] as String),
                      extra: {
                        'channelName': channel,
                        'title':       title,
                        'startTime':   start,
                        'isTeacher':   isTeacher,
                      },
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isLive ? AppColors.error : AppColors.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      textStyle: const TextStyle(fontSize: 11),
                      minimumSize: Size.zero,
                    ),
                    child: Text(isLive ? 'Vào ngay' : 'Vào lớp'),
                  ),
                ),

            ]),
          ]),
        ),
      ),
    );
  }

}



// ─────────────────────────────────────────────────────────────
// Add Document Sheet — lưu thực vào Firestore sub-collection
// sessions/{sessionId}/documents/{docId}
// ─────────────────────────────────────────────────────────────
