// lib/features/sessions/presentation/views/session_detail_screen.dart
//
// Trang chi tiết 1 buổi học:
//   - Thông tin buổi học (tiêu đề, thời gian, trạng thái, giáo viên/học sinh)
//   - Nút vào lớp (nếu đang trong thời gian cho phép)
//   - Tài liệu buổi học (realtime stream)
//   - GV: thêm/xoá tài liệu, sửa tiêu đề, thêm nhận xét
//   - HS: chỉ xem tài liệu

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../../core/constants/app_enums.dart';
import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/di/firebase_providers.dart';
import '../../../auth/domain/entities/user_entity.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/session_detail_provider.dart';
import 'widgets/add_document_sheet.dart';
import 'widgets/document_list.dart';
import 'widgets/edit_note_sheet.dart';
import 'widgets/edit_title_sheet.dart';
import 'widgets/homework_sheet.dart';
import 'widgets/session_info_card.dart';

class SessionDetailScreen extends ConsumerWidget {
  const SessionDetailScreen({
    super.key,
    required this.sessionId,
  });

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateStreamProvider).value;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ref
          .read(firebaseFirestoreProvider)
          .collection(FirestorePaths.sessions)
          .doc(sessionId)
          .snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        if (!snap.hasData || !snap.data!.exists) {
          return Scaffold(
            appBar: AppBar(title: const Text('Buổi học')),
            body: const Center(child: Text('Không tìm thấy buổi học')),
          );
        }

        final raw = {'id': snap.data!.id, ...snap.data!.data()!};
        return _SessionDetailEnricher(
          rawData: raw,
          user: user,
          sessionId: sessionId,
        );
      },
    );
  }
}

// ── Enricher: fetch tên GV/HS từ users nếu null ─────────────
class _SessionDetailEnricher extends ConsumerWidget {
  const _SessionDetailEnricher({
    required this.rawData,
    required this.user,
    required this.sessionId,
  });
  final Map<String, dynamic> rawData;
  final UserEntity? user;
  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final needTeacher = (rawData['teacherName'] as String? ?? '').isEmpty;
    final needStudent = (rawData['studentName'] as String? ?? '').isEmpty;

    if (!needTeacher && !needStudent) {
      return _SessionDetailBody(
          sessionData: rawData, user: user, sessionId: sessionId);
    }

    return FutureBuilder<Map<String, dynamic>>(
      future: _enrich(ref),
      builder: (context, snap) {
        final data = snap.data ?? rawData;
        return _SessionDetailBody(
            sessionData: data, user: user, sessionId: sessionId);
      },
    );
  }

  Future<Map<String, dynamic>> _enrich(WidgetRef ref) async {
    final db = ref.read(firebaseFirestoreProvider);
    final copy = Map<String, dynamic>.from(rawData);
    if ((copy['teacherName'] as String? ?? '').isEmpty &&
        copy['teacherId'] != null) {
      try {
        final s = await db.collection('users').doc(copy['teacherId']).get();
        copy['teacherName'] = s.data()?['displayName'] as String? ?? '';
      } catch (_) {}
    }
    if ((copy['studentName'] as String? ?? '').isEmpty &&
        copy['studentId'] != null) {
      try {
        final s = await db.collection('users').doc(copy['studentId']).get();
        copy['studentName'] = s.data()?['displayName'] as String? ?? '';
      } catch (_) {}
    }
    return copy;
  }
}

// ── Body ──────────────────────────────────────────────────────
class _SessionDetailBody extends ConsumerWidget {
  const _SessionDetailBody({
    required this.sessionData,
    required this.user,
    required this.sessionId,
  });

  final Map<String, dynamic> sessionData;
  final UserEntity? user;
  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isTeacher = user?.isTeacher ?? false;
    final status = SessionStatusX.fromString(
        sessionData['status'] as String? ?? 'scheduled');
    final title = sessionData['title'] as String? ?? 'Buổi học';
    final ts = sessionData['startTime'];
    final start = ts is Timestamp ? ts.toDate() : null;
    final tsEnd = sessionData['endTime'];
    final end = tsEnd is Timestamp ? tsEnd.toDate() : null;
    final channel = sessionData['agoraChannel'] as String?;

    final now = DateTime.now();
    final canEnter = start != null &&
        now.isAfter(start.subtract(const Duration(minutes: 30))) &&
        (end == null || now.isBefore(end.add(const Duration(minutes: 10)))) &&
        status != SessionStatus.completed &&
        status != SessionStatus.cancelled &&
        channel != null;
    final isLive = status == SessionStatus.ongoing;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        slivers: [
          // ── SliverAppBar ──────────────────────────────────
          SliverAppBar(
            expandedHeight: 120,
            floating: false,
            pinned: true,
            backgroundColor: Theme.of(context).colorScheme.surface,
            surfaceTintColor: Colors.transparent,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new, size: 18),
              onPressed: () => context.pop(),
            ),
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.fromLTRB(56, 0, 48, 16),
              title: Text(
                title,
                style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isLive
                        ? [
                            AppColors.error.withValues(alpha: 0.15),
                            AppColors.error.withValues(alpha: 0.05),
                          ]
                        : [
                            AppColors.primary.withValues(alpha: 0.1),
                            AppColors.primary.withValues(alpha: 0.03),
                          ],
                  ),
                ),
              ),
            ),
            actions: [
              if (isTeacher && status == SessionStatus.scheduled) ...[
                IconButton(
                  tooltip: 'Sửa tiêu đề',
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: () => _editTitle(context, ref, title),
                ),
              ],
            ],
          ),

          // ── Content ───────────────────────────────────────
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Nút LIVE / Vào lớp (nổi bật nhất)
                if (canEnter)
                  _EnterClassButton(
                    sessionId: sessionId,
                    channel: channel!,
                    title: title,
                    start: start,
                    isTeacher: isTeacher,
                    isLive: isLive,
                  ),

                if (canEnter) const SizedBox(height: 20),

                // Thông tin buổi học
                SessionInfoCard(
                  sessionData: sessionData,
                  start: start,
                  end: end,
                  status: status,
                  isTeacher: isTeacher,
                ),

                const SizedBox(height: 20),

                // Nhận xét GV
                _TeacherNoteSection(
                  sessionData: sessionData,
                  sessionId: sessionId,
                  isTeacher: isTeacher,
                  ref: ref,
                ),

                const SizedBox(height: 20),

                // Tài liệu buổi học
                _DocumentsSection(
                  sessionId: sessionId,
                  sessionTitle: title,
                  isTeacher: isTeacher,
                  status: status,
                  user: user,
                ),

                const SizedBox(height: 20),

                // Bài tập về nhà
                HomeworkSection(
                  sessionId: sessionId,
                  sessionTitle: title,
                  isTeacher: isTeacher,
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  void _editTitle(BuildContext context, WidgetRef ref, String current) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => EditTitleSheet(
        sessionId: sessionId,
        currentTitle: current,
      ),
    );
  }
}

// ── Enter class button ────────────────────────────────────────
class _EnterClassButton extends StatelessWidget {
  const _EnterClassButton({
    required this.sessionId,
    required this.channel,
    required this.title,
    required this.start,
    required this.isTeacher,
    required this.isLive,
  });

  final String sessionId, channel, title;
  final DateTime? start;
  final bool isTeacher, isLive;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isLive
              ? [AppColors.error, AppColors.error.withValues(alpha: 0.8)]
              : [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: (isLive ? AppColors.error : AppColors.primary)
                .withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push(
            AppRoutes.classroomPath(sessionId),
            extra: {
              'channelName': channel,
              'title': title,
              'startTime': start,
              'isTeacher': isTeacher,
            },
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 24),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isLive
                      ? Icons.radio_button_checked
                      : Icons.video_call_outlined,
                  color: Colors.white,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isLive ? '🔴  Lớp học đang diễn ra' : '🎓  Vào lớp học',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w800),
                    ),
                    Text(
                      isTeacher ? 'Bắt đầu dạy ngay' : 'Tham gia buổi học',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 12),
                    ),
                  ],
                ),
                const Spacer(),
                const Icon(Icons.arrow_forward_ios,
                    color: Colors.white, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Teacher note section ──────────────────────────────────────
class _TeacherNoteSection extends StatelessWidget {
  const _TeacherNoteSection({
    required this.sessionData,
    required this.sessionId,
    required this.isTeacher,
    required this.ref,
  });

  final Map<String, dynamic> sessionData;
  final String sessionId;
  final bool isTeacher;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final note = sessionData['teacherNote'] as String?;
    final hasNote = note != null && note.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          const Text('📝  Nhận xét giáo viên',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const Spacer(),
          if (isTeacher)
            FilledButton.icon(
              onPressed: () => _editNote(context, note ?? ''),
              icon: Icon(
                  hasNote ? Icons.edit_outlined : Icons.add_comment_outlined,
                  size: 14),
              label: Text(hasNote ? 'Sửa nhận xét' : 'Thêm nhận xét',
                  style: const TextStyle(fontSize: 12)),
              style: FilledButton.styleFrom(
                backgroundColor: hasNote
                    ? AppColors.info.withValues(alpha: 0.15)
                    : AppColors.primary,
                foregroundColor: hasNote ? AppColors.info : Colors.white,
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
        ]),
        const SizedBox(height: 8),
        if (hasNote)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.info.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                  color: AppColors.info.withValues(alpha: 0.25)),
            ),
            child: Text(note!,
                style: const TextStyle(
                    fontSize: 13, height: 1.6,
                    color: AppColors.textSecondary)),
          )
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              isTeacher
                  ? 'Chưa có nhận xét. Nhấn "Thêm" để ghi nhận xét cho học sinh.'
                  : 'Giáo viên chưa để lại nhận xét.',
              style: const TextStyle(
                  fontSize: 13, color: AppColors.textSub),
            ),
          ),
      ],
    );
  }

  void _editNote(BuildContext context, String current) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => EditNoteSheet(
        sessionId: sessionId,
        currentNote: current,
      ),
    );
  }
}

// ── Documents section ─────────────────────────────────────────
class _DocumentsSection extends ConsumerWidget {
  const _DocumentsSection({
    required this.sessionId,
    required this.sessionTitle,
    required this.isTeacher,
    required this.status,
    required this.user,
  });

  final String sessionId, sessionTitle;
  final bool isTeacher;
  final SessionStatus status;
  final UserEntity? user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canEdit = isTeacher && status != SessionStatus.cancelled;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          const Text('📎  Tài liệu buổi học',
              style:
                  TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const Spacer(),
          if (canEdit)
            ElevatedButton.icon(
              onPressed: () => _addDocument(context),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('Thêm tài liệu',
                  style: TextStyle(fontSize: 12)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                textStyle: const TextStyle(fontSize: 12),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        DocumentList(
          sessionId: sessionId,
          isTeacher: canEdit,
        ),
      ],
    );
  }

  void _addDocument(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AddDocumentSheet(
        sessionId: sessionId,
        sessionTitle: sessionTitle,
      ),
    );
  }
}
