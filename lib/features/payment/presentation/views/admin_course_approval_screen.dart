// lib/features/payment/presentation/views/admin_course_approval_screen.dart
// Admin duyệt / từ chối khóa học

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/constants/app_enums.dart';
import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/di/firebase_providers.dart';
import '../../../courses/data/models/course_model.dart';
import '../../../courses/domain/entities/course_entity.dart';

class AdminCourseApprovalScreen extends ConsumerWidget {
  const AdminCourseApprovalScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: const Color(0xFF0a0f1e),
      appBar: AppBar(
        backgroundColor: const Color(0xFF080e1d),
        title: const Text('Duyệt khóa học',
            style: TextStyle(color: Colors.white, fontSize: 16)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: ref.read(firebaseFirestoreProvider)
            .collection(FirestorePaths.courses)
            .where('status', isEqualTo: 'pending')
            .orderBy('createdAt', descending: false)
            .snapshots(),
        builder: (_, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(
                color: Color(0xFF3b82f6)));
          }
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) return _empty();
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) {
              final course = CourseModel.fromFirestore(docs[i]).toEntity();
              return _CourseApprovalCard(
                course: course,
                onApprove: () => _updateStatus(context, ref, course.courseId, 'open'),
                onReject:  () => _rejectDialog(context, ref, course),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _updateStatus(BuildContext context, WidgetRef ref,
      String courseId, String status, {String? reason}) async {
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
        backgroundColor: status == 'open'
            ? const Color(0xFF16a34a) : Colors.red,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  Future<void> _rejectDialog(BuildContext context, WidgetRef ref,
      CourseEntity course) async {
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1e293b),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Lý do từ chối',
            style: TextStyle(color: Colors.white, fontSize: 15)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(course.title,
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
                  borderSide: BorderSide(color: Color(0xFF334155))),
              focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: Color(0xFF3b82f6))),
            ),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false),
              child: const Text('Huỷ',
                  style: TextStyle(color: Color(0xFF94a3b8)))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8))),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Từ chối'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await _updateStatus(context, ref, course.courseId, 'rejected',
          reason: ctrl.text.trim());
    }
  }

  Widget _empty() => const Center(child: Column(mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.check_circle_outline, color: Colors.white24, size: 48),
        SizedBox(height: 12),
        Text('Không có khóa học nào chờ duyệt',
            style: TextStyle(color: Colors.white38, fontSize: 14)),
      ]));
}

class _CourseApprovalCard extends StatelessWidget {
  const _CourseApprovalCard({
    required this.course,
    required this.onApprove,
    required this.onReject,
  });
  final CourseEntity course;
  final VoidCallback onApprove, onReject;

  String _fmt(double v) {
    final n = v.toInt();
    return '${n.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ';
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFF1e293b),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.4)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Header
      Row(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(6),
          ),
          child: const Text('Chờ duyệt',
              style: TextStyle(color: Color(0xFFF59E0B), fontSize: 9,
                  fontWeight: FontWeight.w700)),
        ),
        const Spacer(),
        Text(DateFormat('dd/MM/yyyy').format(course.createdAt),
            style: const TextStyle(color: Colors.white38, fontSize: 10)),
      ]),
      const SizedBox(height: 10),

      // Course title + teacher
      Text(course.title, style: const TextStyle(color: Colors.white,
          fontSize: 14, fontWeight: FontWeight.w700),
          maxLines: 2, overflow: TextOverflow.ellipsis),
      const SizedBox(height: 3),
      Text('GV: ${course.teacherName ?? course.teacherId}',
          style: const TextStyle(color: Colors.white54, fontSize: 11)),

      const SizedBox(height: 10),

      // Info chips
      Wrap(spacing: 6, runSpacing: 6, children: [
        _chip(Icons.attach_money, course.formattedPrice,
            const Color(0xFF16a34a)),
        _chip(Icons.calendar_today_outlined,
            '${course.totalSessions} buổi', const Color(0xFF3b82f6)),
        _chip(Icons.people_outline,
            'Max ${course.maxStudents} HS', const Color(0xFF7c3aed)),
        _chip(Icons.subject_outlined, course.subject, Colors.white38),
      ]),

      const SizedBox(height: 8),
      Text(course.description,
          style: const TextStyle(color: Colors.white38, fontSize: 11,
              height: 1.4),
          maxLines: 3, overflow: TextOverflow.ellipsis),

      const Divider(color: Color(0xFF334155), height: 20),

      // Actions
      Row(children: [
        Expanded(child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            side: const BorderSide(color: Colors.red),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: onReject,
          child: const Text('Từ chối',
              style: TextStyle(color: Colors.red, fontSize: 13)),
        )),
        const SizedBox(width: 10),
        Expanded(child: FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF16a34a),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: onApprove,
          child: const Text('Duyệt',
              style: TextStyle(fontSize: 13)),
        )),
      ]),
    ]),
  );

  Widget _chip(IconData icon, String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 11, color: color),
      const SizedBox(width: 4),
      Text(label, style: TextStyle(color: color, fontSize: 10,
          fontWeight: FontWeight.w500)),
    ]),
  );
}