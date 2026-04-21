// lib/features/sessions/presentation/views/widgets/homework_sheet.dart
//
// Bài tập về nhà — subcollection: sessions/{sessionId}/homework/{id}
// Schema: name, extension, size, downloadUrl, storagePath, description, dueDate, uploadedAt
// GV: thêm đề bài (upload file hoặc link + mô tả + hạn nộp)
// HS: xem + nộp bài (upload file vào homework/{id}/submissions/{studentId})

import 'dart:typed_data';

// Conditional import: web dùng showOpenFilePicker, mobile dùng FilePicker
import 'file_picker_helper_web.dart'
if (dart.library.io) 'file_picker_helper_stub.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/constants/firestore_paths.dart';
import '../../../../../core/di/firebase_providers.dart';
import '../../../../auth/presentation/providers/auth_provider.dart';

// ── Homework list widget (dùng trong session_detail_screen) ──




class HomeworkSection extends ConsumerWidget {
  const HomeworkSection({
    super.key,
    required this.sessionId,
    required this.sessionTitle,
    required this.isTeacher,
  });

  final String sessionId, sessionTitle;
  final bool isTeacher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Text('📚  Bài tập về nhà',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const Spacer(),
        if (isTeacher)
          ElevatedButton.icon(
            onPressed: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              useSafeArea: true,
              builder: (_) => AddHomeworkSheet(
                sessionId: sessionId,
                sessionTitle: sessionTitle,
              ),
            ),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Giao bài', style: TextStyle(fontSize: 12)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.secondary,
              minimumSize: const Size(0, 34),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
          ),
      ]),
      const SizedBox(height: 12),
      _HomeworkList(sessionId: sessionId, isTeacher: isTeacher),
    ]);
  }
}

class _HomeworkList extends ConsumerWidget {
  const _HomeworkList({required this.sessionId, required this.isTeacher});
  final String sessionId;
  final bool isTeacher;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateStreamProvider).value;
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection(FirestorePaths.sessions)
          .doc(sessionId)
          .collection('homework')
          .orderBy('uploadedAt', descending: true)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final docs = snap.data!.docs;
        if (docs.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              isTeacher ? 'Chưa có bài tập. Nhấn "Giao bài" để thêm.' : 'Chưa có bài tập nào.',
              style: const TextStyle(fontSize: 13, color: AppColors.textSub),
            ),
          );
        }
        return Column(
          children: docs.map((d) {
            final data = d.data() as Map<String, dynamic>;
            return _HomeworkTile(
              homeworkId: d.id,
              sessionId: sessionId,
              data: data,
              isTeacher: isTeacher,
              studentId: user?.id ?? '',
              studentName: user?.displayName ?? '',
              docRef: d.reference,
            );
          }).toList(),
        );
      },
    );
  }
}

class _HomeworkTile extends ConsumerStatefulWidget {
  const _HomeworkTile({
    required this.homeworkId,
    required this.sessionId,
    required this.data,
    required this.isTeacher,
    required this.studentId,
    required this.studentName,
    required this.docRef,
  });
  final String homeworkId, sessionId, studentId, studentName;
  final Map<String, dynamic> data;
  final bool isTeacher;
  final DocumentReference docRef;

  @override
  ConsumerState<_HomeworkTile> createState() => _HomeworkTileState();
}

class _HomeworkTileState extends ConsumerState<_HomeworkTile> {
  bool _submitting = false;
  double _pct = 0;

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('dd/MM/yyyy');
    final name = widget.data['name'] as String? ?? 'Bài tập';
    final desc = widget.data['description'] as String? ?? '';
    final url  = widget.data['downloadUrl'] as String?;
    final dueTs = widget.data['dueDate'];
    final due   = dueTs is Timestamp ? dueTs.toDate() : null;
    final ext   = widget.data['extension'] as String? ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: AppColors.secondary.withValues(alpha: 0.3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Header
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          child: Row(children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: AppColors.secondary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(_extIcon(ext), color: AppColors.secondary, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 13)),
              if (due != null)
                Text('Hạn nộp: ${df.format(due)}',
                    style: TextStyle(
                        fontSize: 11,
                        color: due.isBefore(DateTime.now())
                            ? AppColors.error : AppColors.textSub)),
            ])),
            if (widget.isTeacher)
              IconButton(
                icon: const Icon(Icons.delete_outline,
                    size: 18, color: AppColors.error),
                onPressed: () => _delete(),
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
              ),
          ]),
        ),
        if (desc.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: Text(desc,
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSecondary)),
          ),
        // Actions
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: Row(children: [
            if (url != null && url.isNotEmpty)
              TextButton.icon(
                onPressed: () => _copyUrl(context, url),
                icon: const Icon(Icons.download_outlined, size: 14),
                label: const Text('Tải đề bài', style: TextStyle(fontSize: 11)),
                style: TextButton.styleFrom(
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4)),
              ),
            const Spacer(),
            if (!widget.isTeacher) ...[
              // Nộp bài
              if (_submitting)
                Row(children: [
                  SizedBox(width: 80,
                      child: LinearProgressIndicator(value: _pct, minHeight: 4)),
                  const SizedBox(width: 6),
                  Text('${(_pct*100).round()}%',
                      style: const TextStyle(fontSize: 10)),
                ])
              else
                ElevatedButton.icon(
                  onPressed: _submitting ? null : _submitHomework,
                  icon: const Icon(Icons.upload_outlined, size: 14),
                  label: const Text('Nộp bài', style: TextStyle(fontSize: 11)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    minimumSize: const Size(0, 30),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                ),
            ],
            // GV xem số bài nộp
            if (widget.isTeacher)
              _SubmissionCount(
                  sessionId: widget.sessionId,
                  homeworkId: widget.homeworkId),
          ]),
        ),
      ]),
    );
  }

  void _copyUrl(BuildContext context, String url) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text('Link: $url', maxLines: 1, overflow: TextOverflow.ellipsis),
      action: SnackBarAction(label: 'OK', onPressed: () {}),
    ));
  }

  Future<void> _submitHomework() async {
    final picked = await pickFileForUpload(['pdf','png','jpg','jpeg','docx','zip']);
    if (picked == null) return;
    await _doSubmit(picked.bytes, picked.name);
  }

  Future<void> _doSubmit(Uint8List bytes, String fileName) async {
    try {
      final path = 'sessions/${widget.sessionId}/homework/'
          '${widget.homeworkId}/submissions/${widget.studentId}_$fileName';
      final storageRef = FirebaseStorage.instance.ref(path);
      final task = storageRef.putData(bytes,
          SettableMetadata(contentType: 'application/octet-stream'));
      task.snapshotEvents.listen((s) {
        if (mounted) setState(() => _pct = s.bytesTransferred / s.totalBytes);
      });
      await task;
      final url = await storageRef.getDownloadURL();
      await widget.docRef.collection('submissions').doc(widget.studentId).set({
        'studentId':   widget.studentId,
        'studentName': widget.studentName,
        'fileName':    fileName,
        'downloadUrl': url,
        'storagePath': path,
        'submittedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('✅ Đã nộp bài thành công'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Lỗi nộp bài: $e'),
        backgroundColor: AppColors.error,
      ));
    } finally {
      if (mounted) setState(() { _submitting = false; _pct = 0; });
    }
  }

  Future<void> _delete() async {
    final spath = widget.data['storagePath'] as String?;
    if (spath != null) {
      try { await FirebaseStorage.instance.ref(spath).delete(); } catch (_) {}
    }
    await widget.docRef.delete();
  }

  IconData _extIcon(String ext) => switch (ext) {
    'pdf'  => Icons.picture_as_pdf_outlined,
    'png' || 'jpg' || 'jpeg' => Icons.image_outlined,
    'docx' => Icons.description_outlined,
    'link' => Icons.link_outlined,
    _ => Icons.assignment_outlined,
  };
}

class _SubmissionCount extends StatelessWidget {
  const _SubmissionCount({required this.sessionId, required this.homeworkId});
  final String sessionId, homeworkId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection(FirestorePaths.sessions)
          .doc(sessionId)
          .collection('homework')
          .doc(homeworkId)
          .collection('submissions')
          .snapshots(),
      builder: (_, snap) {
        final count = snap.data?.docs.length ?? 0;
        return Text('$count bài đã nộp',
            style: const TextStyle(fontSize: 11, color: AppColors.textSub));
      },
    );
  }
}

// ── Add Homework Sheet (GV dùng) ──────────────────────────────
class AddHomeworkSheet extends ConsumerStatefulWidget {
  const AddHomeworkSheet({
    super.key,
    required this.sessionId,
    required this.sessionTitle,
  });
  final String sessionId, sessionTitle;

  @override
  ConsumerState<AddHomeworkSheet> createState() => _AddHomeworkSheetState();
}

class _AddHomeworkSheetState extends ConsumerState<AddHomeworkSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _descCtrl  = TextEditingController();
  final _linkCtrl  = TextEditingController();
  final _nameCtrl  = TextEditingController();
  DateTime? _dueDate;
  bool _uploading  = false;
  double _pct      = 0;
  bool _savingLink = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _descCtrl.dispose();
    _linkCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Widget _buildDueDateRow() => Row(children: [
    const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.textSub),
    const SizedBox(width: 8),
    Text(
      _dueDate != null
          ? 'Hạn nộp: ${DateFormat('dd/MM/yyyy').format(_dueDate!)}'
          : 'Chọn hạn nộp bài (tuỳ chọn)',
      style: TextStyle(
          fontSize: 12,
          color: _dueDate != null ? AppColors.warning : AppColors.textSub),
    ),
    const Spacer(),
    TextButton(
      onPressed: _pickDueDate,
      child: Text(_dueDate != null ? 'Đổi' : 'Chọn',
          style: const TextStyle(fontSize: 12)),
    ),
  ]);

  Future<void> _pickAndUpload() async {
    final picked = await pickFileForUpload(['pdf','png','jpg','jpeg','docx']);
    if (picked == null) return;
    await _doUpload(picked.bytes, picked.name);
  }

  Future<void> _doUpload(Uint8List bytes, String fileName) async {
    final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
    setState(() { _uploading = true; _pct = 0; });
    try {
      final path = 'sessions/${widget.sessionId}/homework/'
          '${DateTime.now().millisecondsSinceEpoch}_$fileName';
      final storageRef = FirebaseStorage.instance.ref(path);
      final task = storageRef.putData(bytes,
          SettableMetadata(contentType: 'application/octet-stream'));
      task.snapshotEvents.listen((s) {
        if (mounted) setState(() => _pct = s.bytesTransferred / s.totalBytes);
      });
      await task;
      final url = await storageRef.getDownloadURL();
      final user = ref.read(authStateStreamProvider).value;
      await ref.read(firebaseFirestoreProvider)
          .collection(FirestorePaths.sessions)
          .doc(widget.sessionId)
          .collection('homework')
          .add({
        'name':           fileName,
        'extension':      ext,
        'size':           bytes.length,
        'downloadUrl':    url,
        'storagePath':    path,
        'description':    _descCtrl.text.trim(),
        'dueDate':        _dueDate != null ? Timestamp.fromDate(_dueDate!) : null,
        'uploadedBy':     user?.id,
        'uploadedByName': user?.displayName,
        'uploadedAt':     FieldValue.serverTimestamp(),
      });
      if (mounted) { Navigator.pop(context); _snack('Đã giao bài tập'); }
    } catch (e) {
      _snack('Lỗi: $e', error: true);
    } finally {
      if (mounted) setState(() { _uploading = false; _pct = 0; });
    }
  }

  Future<void> _saveLink() async {
    final url = _linkCtrl.text.trim();
    if (url.isEmpty) { _snack('Nhập link bài tập', error: true); return; }
    if (!url.startsWith('http')) { _snack('Link phải bắt đầu bằng https://', error: true); return; }
    setState(() => _savingLink = true);
    try {
      final user = ref.read(authStateStreamProvider).value;
      final name = _nameCtrl.text.trim().isEmpty ? 'Bài tập' : _nameCtrl.text.trim();
      await ref.read(firebaseFirestoreProvider)
          .collection(FirestorePaths.sessions)
          .doc(widget.sessionId)
          .collection('homework')
          .add({
        'name':        name,
        'extension':   'link',
        'size':        0,
        'downloadUrl': url,
        'storagePath': null,
        'description': _descCtrl.text.trim(),
        'dueDate':     _dueDate != null ? Timestamp.fromDate(_dueDate!) : null,
        'uploadedBy':  user?.id,
        'uploadedByName': user?.displayName,
        'uploadedAt':  FieldValue.serverTimestamp(),
      });
      if (mounted) { Navigator.pop(context); _snack('Đã giao bài tập'); }
    } catch (e) {
      setState(() => _savingLink = false);
      _snack('Lỗi: $e', error: true);
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? AppColors.error : AppColors.success,
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        left: 20, right: 20, top: 20,
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Center(child: Container(
          width: 40, height: 4, margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
        )),
        const Row(children: [
          Icon(Icons.assignment_outlined, color: AppColors.secondary),
          SizedBox(width: 8),
          Text('Giao bài tập về nhà',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 12),
        // Mô tả
        TextField(
          controller: _descCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Hướng dẫn / mô tả (tuỳ chọn)',
            hintText: 'VD: Làm bài tập trang 25-27, chụp ảnh nộp...',
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        _buildDueDateRow(),
        const Divider(height: 16),
        TabBar(
          controller: _tabs,
          tabs: const [
            Tab(icon: Icon(Icons.upload_file, size: 16), text: 'File đề bài'),
            Tab(icon: Icon(Icons.link, size: 16), text: 'Link đề bài'),
          ],
          labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 120,
          child: TabBarView(controller: _tabs, children: [
            // Upload file
            _uploading
                ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              ClipRRect(borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(value: _pct, minHeight: 6)),
              const SizedBox(height: 8),
              Text('${(_pct*100).round()}%',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSub)),
            ])
                : GestureDetector(
              onTap: _uploading ? null : _pickAndUpload,
              child: Container(
                width: double.infinity, height: 64,
                decoration: BoxDecoration(
                  border: Border.all(color: AppColors.secondary.withValues(alpha: 0.5), width: 1.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.cloud_upload_outlined, size: 22, color: AppColors.secondary),
                  SizedBox(width: 8),
                  Text('Chọn file đề bài', style: TextStyle(
                      fontSize: 13, color: AppColors.secondary, fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
            // Link
            Column(children: [
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                    labelText: 'Tên bài tập', isDense: true,
                    prefixIcon: Icon(Icons.title_outlined)),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _linkCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                    labelText: 'Link đề bài *', isDense: true,
                    prefixIcon: Icon(Icons.link_outlined)),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity, height: 36,
                child: ElevatedButton(
                  onPressed: _savingLink ? null : _saveLink,
                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.secondary),
                  child: Text(_savingLink ? 'Đang lưu...' : 'Giao bài'),
                ),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}