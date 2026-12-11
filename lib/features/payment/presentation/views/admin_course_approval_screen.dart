import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/di/firebase_providers.dart';
import '../../../courses/data/models/course_model.dart';
import '../../../courses/domain/entities/course_entity.dart';
import '../widgets/payment_widgets.dart';

class AdminCourseApprovalScreen extends ConsumerWidget {
  const AdminCourseApprovalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: kPayBg,
      appBar: paymentAppBar('Duyệt khóa học'),
      body: StreamBuilder<QuerySnapshot>(
        stream: ref
            .read(firebaseFirestoreProvider)
            .collection(FirestorePaths.courses)
            .where('status', isEqualTo: 'pending')
            .orderBy('createdAt', descending: false)
            .snapshots(),
        builder: (_, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const PaymentLoading();
          }
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) return const PaymentEmpty(
            icon:    Icons.check_circle_outline,
            message: 'Không có khóa học nào chờ duyệt',
          );

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) {
              final course = CourseModel.fromFirestore(docs[i]).toEntity();
              return _CourseApprovalCard(
                course:    course,
                onApprove: () => _updateStatus(context, ref, course.courseId, 'open'),
                onReject:  () => _rejectDialog(context, ref, course),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _updateStatus(
      BuildContext context, WidgetRef ref, String courseId, String status,
      {String? reason}) async {
    await ref.read(firebaseFirestoreProvider)
        .collection(FirestorePaths.courses)
        .doc(courseId)
        .update({
      'status': status,
      if (reason != null) 'rejectedReason': reason,
      'reviewedAt': FieldValue.serverTimestamp(),
    });
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(status == 'open' ? '✅ Đã duyệt khóa học' : '❌ Đã từ chối'),
        backgroundColor: status == 'open' ? kPayGreen : Colors.red,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<void> _rejectDialog(
      BuildContext context, WidgetRef ref, CourseEntity course) async {
    final ctrl      = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _RejectDialog(courseTitle: course.title, ctrl: ctrl),
    );
    if (confirmed == true && context.mounted) {
      await _updateStatus(context, ref, course.courseId, 'rejected',
          reason: ctrl.text.trim());
    }
  }
}

// ── Course approval card ──────────────────────────────────────

class _CourseApprovalCard extends StatelessWidget {
  const _CourseApprovalCard({
    required this.course,
    required this.onApprove,
    required this.onReject,
  });
  final CourseEntity course;
  final VoidCallback onApprove, onReject;

  @override
  Widget build(BuildContext context) => SurfaceCard(
    borderColor: kPayAmber.withValues(alpha: 0.4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        StatusBadge(label: 'Chờ duyệt', color: kPayAmber),
        const Spacer(),
        Text(DateFormat('dd/MM/yyyy').format(course.createdAt),
            style: const TextStyle(color: Colors.white38, fontSize: 10)),
      ]),
      const SizedBox(height: 10),
      Text(course.title, style: const TextStyle(
          color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
          maxLines: 2, overflow: TextOverflow.ellipsis),
      const SizedBox(height: 3),
      Text('GV: ${course.teacherName ?? course.teacherId}',
          style: const TextStyle(color: Colors.white54, fontSize: 11)),
      const SizedBox(height: 10),
      Wrap(spacing: 6, runSpacing: 6, children: [
        InfoChip(icon: Icons.attach_money, label: course.formattedPrice, color: kPayGreen),
        InfoChip(icon: Icons.calendar_today_outlined,
            label: '${course.totalSessions} buổi', color: kPayBlue),
        InfoChip(icon: Icons.people_outline,
            label: 'Max ${course.maxStudents} HS', color: const Color(0xFF7c3aed)),
        InfoChip(icon: Icons.subject_outlined, label: course.subject, color: Colors.white38),
      ]),
      const SizedBox(height: 8),
      Text(course.description, style: const TextStyle(
          color: Colors.white38, fontSize: 11, height: 1.4),
          maxLines: 3, overflow: TextOverflow.ellipsis),
      const Divider(color: kPayBorder, height: 20),
      Row(children: [
        Expanded(child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: Colors.red),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: onReject,
          child: const Text('Từ chối', style: TextStyle(color: Colors.red, fontSize: 13)),
        )),
        const SizedBox(width: 10),
        Expanded(child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: kPayGreen,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: onApprove,
          child: const Text('Duyệt', style: TextStyle(fontSize: 13)),
        )),
      ]),
    ]),
  );
}

// ── Reject dialog ─────────────────────────────────────────────

class _RejectDialog extends StatelessWidget {
  const _RejectDialog({required this.courseTitle, required this.ctrl});
  final String courseTitle;
  final TextEditingController ctrl;

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: kPaySurface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    title: const Text('Lý do từ chối',
        style: TextStyle(color: Colors.white, fontSize: 15)),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      Text(courseTitle,
          style: const TextStyle(color: Colors.white54, fontSize: 12)),
      const SizedBox(height: 12),
      TextField(
        controller: ctrl,
        maxLines: 3,
        style: const TextStyle(color: Colors.white, fontSize: 13),
        decoration: const InputDecoration(
          hintText: 'Nhập lý do từ chối...',
          hintStyle: TextStyle(color: Colors.white38),
          enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: kPayBorder)),
          focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: kPayBlue)),
        ),
      ),
    ]),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Huỷ', style: TextStyle(color: Color(0xFF94a3b8))),
      ),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: Colors.red,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Từ chối'),
      ),
    ],
  );
}
