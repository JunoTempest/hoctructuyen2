// lib/features/history/presentation/views/history_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/di/firebase_providers.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

part 'history_screen.g.dart';

@riverpod
Future<List<Map<String, dynamic>>> completedSessions(Ref ref) async {
  final user = ref.watch(authStateStreamProvider).value;
  if (user == null) return [];
  final db    = ref.read(firebaseFirestoreProvider);
  final field = user.isTeacher ? 'teacherId' : 'studentId';

  final snap = await db
      .collection(FirestorePaths.sessions)
      .where(field, isEqualTo: user.id)
      .where('status', isEqualTo: 'completed')
      .get();
  final list = snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
  list.sort((a, b) {
    final at = a['startTime'];
    final bt = b['startTime'];
    if (at == null && bt == null) return 0;
    if (at == null) return 1;
    if (bt == null) return -1;
    return (bt as dynamic).toDate().compareTo((at as dynamic).toDate());
  });
  return list;
}

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user        = ref.watch(authStateStreamProvider).value;
    final sessionsAsync = ref.watch(completedSessionsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Lịch sử')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(completedSessionsProvider),
        child: sessionsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error:   (e, _) => Center(child: Text('Lỗi: $e')),
          data:    (sessions) {
            if (sessions.isEmpty) {
              return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.history, size: 64, color: AppColors.textSub),
                const SizedBox(height: 16),
                Text(
                  user?.isTeacher == true
                      ? 'Chưa có buổi dạy nào hoàn thành'
                      : 'Chưa có buổi học nào hoàn thành',
                  style: const TextStyle(color: AppColors.textSub, fontSize: 15)),
              ]));
            }
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: sessions.length,
              itemBuilder: (_, i) => _SessionCard(
                session:   sessions[i],
                isTeacher: user?.isTeacher ?? false,
                onNoteUpdated: () => ref.invalidate(completedSessionsProvider),
              ),
            );
          },
        ),
      ),
    );
  }
}

// ── Session card ──────────────────────────────────────────────
class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.session,
    required this.isTeacher,
    required this.onNoteUpdated,
  });
  final Map<String, dynamic> session;
  final bool isTeacher;
  final VoidCallback onNoteUpdated;

  @override
  Widget build(BuildContext context) {
    final df   = DateFormat('HH:mm  dd/MM/yyyy');
    final start = session['startTime'] is Timestamp
        ? (session['startTime'] as Timestamp).toDate() : null;
    final title        = session['title']       as String? ?? 'Buổi học';
    final courseName   = session['courseName']  as String?;
    final hasRecording = session['recordingUrl'] != null;
    final hasAiReview  = session['aiReview']     != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
          builder: (_) => _DetailSheet(
            session: session, isTeacher: isTeacher,
            onNoteUpdated: onNoteUpdated,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                width: 42, height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.video_call_outlined,
                    color: AppColors.primary, size: 22)),
              const SizedBox(width: 12),
              Expanded(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 14)),
                if (courseName != null)
                  Text(courseName, style: const TextStyle(
                      fontSize: 12, color: AppColors.textSub)),
              ])),
              Text(start != null ? df.format(start) : '--',
                  style: const TextStyle(fontSize: 11, color: AppColors.textSub)),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              _Tag(hasRecording ? '🎥 Recording' : '🎥 Chưa có',
                  hasRecording ? AppColors.success : AppColors.textSub),
              const SizedBox(width: 8),
              _Tag(hasAiReview ? '🤖 AI đánh giá' : '🤖 Chưa đánh giá',
                  hasAiReview ? AppColors.info : AppColors.textSub),
              if (isTeacher) ...[
                const SizedBox(width: 8),
                _Tag(session['teacherNote'] != null ? '📝 Đã nhận xét' : '📝 Chưa nhận xét',
                    session['teacherNote'] != null ? AppColors.warning : AppColors.textSub),
              ],
            ]),
          ]),
        ),
      ),
    );
  }
}

// ── Detail sheet ──────────────────────────────────────────────
class _DetailSheet extends ConsumerWidget {
  const _DetailSheet({
    required this.session, required this.isTeacher,
    required this.onNoteUpdated,
  });
  final Map<String, dynamic> session;
  final bool isTeacher;
  final VoidCallback onNoteUpdated;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final df           = DateFormat('HH:mm  dd/MM/yyyy');
    final start        = session['startTime'] is Timestamp
        ? (session['startTime'] as Timestamp).toDate() : null;
    final aiReview     = session['aiReview']     as String?;
    final recordingUrl = session['recordingUrl'] as String?;
    final teacherNote  = session['teacherNote']  as String?;

    return DraggableScrollableSheet(
      initialChildSize: 0.65, maxChildSize: 0.95, minChildSize: 0.4,
      expand: false,
      builder: (_, sc) => ListView(
        controller: sc,
        padding: const EdgeInsets.all(24),
        children: [
          Center(child: Container(width: 40, height: 4,
              decoration: BoxDecoration(color: AppColors.border,
                  borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 16),
          Text(session['title'] as String? ?? 'Buổi học',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(start != null ? df.format(start) : '--',
              style: const TextStyle(color: AppColors.textSub)),
          const Divider(height: 24),

          _InfoRow('ID buổi học',  session['id']           as String? ?? '--'),
          _InfoRow('Kênh Agora',   session['agoraChannel'] as String? ?? '--'),
          _InfoRow('Khoá học',     session['courseName']   as String? ?? '--'),

          // Recording
          if (recordingUrl != null) ...[
            const SizedBox(height: 16),
            const Text('🎥 Recording',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {},  // TODO: open video player
              icon: const Icon(Icons.play_circle_outline),
              label: const Text('Xem lại buổi học'),
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size(double.infinity, 44)),
            ),
          ],

          // AI review
          if (aiReview != null) ...[
            const SizedBox(height: 16),
            const Text('🤖 Nhận xét AI',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.info.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.info.withValues(alpha: 0.3))),
              child: Text(aiReview,
                  style: const TextStyle(fontSize: 13, height: 1.5))),
          ],

          // Teacher note
          const SizedBox(height: 16),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('📝 Nhận xét của giáo viên',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            if (isTeacher)
              TextButton.icon(
                onPressed: () => _editNote(context, ref, teacherNote),
                icon: const Icon(Icons.edit_outlined, size: 14),
                label: Text(teacherNote != null ? 'Sửa' : 'Thêm',
                    style: const TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    minimumSize: Size.zero),
              ),
          ]),
          const SizedBox(height: 8),
          teacherNote != null
              ? Text(teacherNote,
                  style: const TextStyle(fontSize: 13, height: 1.5,
                      color: AppColors.textSecondary))
              : Text(
                  isTeacher ? 'Chưa có nhận xét. Nhấn "Thêm" để ghi chú.'
                            : 'Giáo viên chưa để lại nhận xét.',
                  style: const TextStyle(
                      color: AppColors.textSub, fontStyle: FontStyle.italic)),
        ],
      ),
    );
  }

  void _editNote(BuildContext context, WidgetRef ref, String? existing) {
    final ctrl = TextEditingController(text: existing ?? '');
    showDialog(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Text('Nhận xét buổi học'),
        content: TextField(
          controller: ctrl,
          maxLines: 6,
          decoration: const InputDecoration(
              hintText: 'Nhập nhận xét về buổi học, học sinh...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Huỷ')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dCtx);
              final note = ctrl.text.trim();
              if (note.isEmpty) return;
              try {
                await ref.read(firebaseFirestoreProvider)
                    .collection(FirestorePaths.sessions)
                    .doc(session['id'] as String)
                    .update({'teacherNote': note,
                              'noteUpdatedAt': FieldValue.serverTimestamp()});
                onNoteUpdated();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                    content: Text('✅ Đã lưu nhận xét'),
                    backgroundColor: AppColors.success,
                    behavior: SnackBarBehavior.floating));
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text('Lỗi: $e'),
                      backgroundColor: AppColors.error));
                }
              }
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }
}

// ── Widgets ───────────────────────────────────────────────────
class _Tag extends StatelessWidget {
  const _Tag(this.label, this.color);
  final String label; final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20)),
    child: Text(label, style: TextStyle(
        fontSize: 11, color: color, fontWeight: FontWeight.w500)));
}

Widget _InfoRow(String label, String value) => Padding(
  padding: const EdgeInsets.only(bottom: 8),
  child: Row(children: [
    SizedBox(width: 110, child: Text(label,
        style: const TextStyle(fontSize: 12, color: AppColors.textSub))),
    Expanded(child: Text(value, style: const TextStyle(fontSize: 12))),
  ]),
);
