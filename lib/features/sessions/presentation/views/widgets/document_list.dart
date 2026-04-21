// lib/features/sessions/presentation/views/widgets/document_list.dart
// Schema: name, extension, downloadUrl, storagePath, size, uploadedByName, uploadedAt

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/constants/firestore_paths.dart';
import '../../../../../core/di/firebase_providers.dart';

class DocumentList extends ConsumerWidget {
  const DocumentList({
    super.key,
    required this.sessionId,
    required this.isTeacher,
  });

  final String sessionId;
  final bool isTeacher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return StreamBuilder<QuerySnapshot>(
      stream: ref.read(firebaseFirestoreProvider)
          .collection(FirestorePaths.sessions)
          .doc(sessionId)
          .collection('documents')
          .orderBy('uploadedAt')
          .snapshots(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(children: [
              Icon(Icons.folder_open_outlined, size: 40,
                  color: AppColors.textSub.withValues(alpha: 0.5)),
              const SizedBox(height: 8),
              Text(
                isTeacher
                    ? 'Chưa có tài liệu. Nhấn "Thêm tài liệu" để upload.'
                    : 'Giáo viên chưa thêm tài liệu cho buổi học này.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.textSub),
              ),
            ]),
          );
        }
        return Column(
          children: docs.map((d) => _DocumentTile(
            doc: d,
            sessionId: sessionId,
            isTeacher: isTeacher,
          )).toList(),
        );
      },
    );
  }
}

class _DocumentTile extends ConsumerWidget {
  const _DocumentTile({
    required this.doc,
    required this.sessionId,
    required this.isTeacher,
  });

  final QueryDocumentSnapshot doc;
  final String sessionId;
  final bool isTeacher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = doc.data() as Map<String, dynamic>;
    final name  = data['name']           as String? ?? 'Tài liệu';
    final ext   = (data['extension']     as String? ?? '').toLowerCase();
    final url   = data['downloadUrl']    as String? ?? '';
    final spath = data['storagePath']    as String?;
    final size  = data['size']           as int?    ?? 0;
    final byName = data['uploadedByName'] as String?;
    final ts    = data['uploadedAt'];
    final date  = ts is Timestamp
        ? DateFormat('dd/MM HH:mm').format(ts.toDate()) : '';

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _copyLink(context, url),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(children: [
              Container(
                width: 40, height: 40,
                decoration: BoxDecoration(
                  color: _extColor(ext).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(_extIcon(ext), size: 20, color: _extColor(ext)),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 2),
                Text(
                  [
                    if (size > 0) _sizeStr(size),
                    if (byName != null && byName.isNotEmpty) byName,
                    if (date.isNotEmpty) date,
                  ].join('  ·  '),
                  style: const TextStyle(fontSize: 10, color: AppColors.textSub),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                ),
              ])),
              const SizedBox(width: 8),
              Column(children: [
                IconButton(
                  tooltip: 'Sao chép link',
                  icon: const Icon(Icons.copy_outlined,
                      size: 16, color: AppColors.primary),
                  onPressed: () => _copyLink(context, url),
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                ),
                if (isTeacher)
                  IconButton(
                    tooltip: 'Xoá tài liệu',
                    icon: const Icon(Icons.delete_outline,
                        size: 16, color: AppColors.error),
                    onPressed: () => _confirmDelete(context, ref, spath),
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    padding: EdgeInsets.zero,
                  ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  void _copyLink(BuildContext context, String url) {
    Clipboard.setData(ClipboardData(text: url));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Row(children: [
        const Icon(Icons.check_circle_outline, color: Colors.white, size: 16),
        const SizedBox(width: 8),
        Expanded(child: Text('Đã copy link',
            maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
      backgroundColor: AppColors.success,
      behavior: SnackBarBehavior.floating,
      duration: const Duration(seconds: 2),
    ));
  }

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, String? spath) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Xoá tài liệu'),
        content: const Text('Bạn chắc chắn muốn xoá tài liệu này?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false),
              child: const Text('Huỷ')),
          TextButton(onPressed: () => Navigator.pop(context, true),
              child: const Text('Xoá',
                  style: TextStyle(color: AppColors.error))),
        ],
      ),
    );
    if (confirm == true) {
      if (spath != null) {
        try { await FirebaseStorage.instance.ref(spath).delete(); } catch (_) {}
      }
      await ref.read(firebaseFirestoreProvider)
          .collection(FirestorePaths.sessions)
          .doc(sessionId)
          .collection('documents')
          .doc(doc.id)
          .delete();
    }
  }

  IconData _extIcon(String ext) => switch (ext) {
    'pdf'  => Icons.picture_as_pdf_outlined,
    'png' || 'jpg' || 'jpeg' => Icons.image_outlined,
    'pptx' => Icons.slideshow_outlined,
    'docx' => Icons.description_outlined,
    'link' => Icons.link_outlined,
    _ => Icons.insert_drive_file_outlined,
  };

  Color _extColor(String ext) => switch (ext) {
    'pdf'  => AppColors.error,
    'png' || 'jpg' || 'jpeg' => AppColors.success,
    'pptx' => AppColors.warning,
    'docx' => AppColors.info,
    'link' => AppColors.primary,
    _ => AppColors.textSub,
  };

  String _sizeStr(int bytes) {
    if (bytes == 0) return '';
    if (bytes < 1024) return '${bytes}B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)}KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)}MB';
  }
}
