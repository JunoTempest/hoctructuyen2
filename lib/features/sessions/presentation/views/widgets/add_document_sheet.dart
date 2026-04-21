// lib/features/sessions/presentation/views/widgets/add_document_sheet.dart
//
// Upload dùng window.showOpenFilePicker() (File System Access API, Chrome 86+)
// Không dùng file_picker để tránh lỗi addEventListener trên Flutter Web

import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Conditional import: web dùng showOpenFilePicker, mobile dùng FilePicker
import 'file_picker_helper_web.dart'
if (dart.library.io) 'file_picker_helper_stub.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/constants/firestore_paths.dart';
import '../../../../../core/di/firebase_providers.dart';
import '../../../../auth/presentation/providers/auth_provider.dart';

class AddDocumentSheet extends ConsumerStatefulWidget {
  const AddDocumentSheet({
    super.key,
    required this.sessionId,
    required this.sessionTitle,
  });
  final String sessionId, sessionTitle;

  @override
  ConsumerState<AddDocumentSheet> createState() => _AddDocumentSheetState();
}

class _AddDocumentSheetState extends ConsumerState<AddDocumentSheet>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool   _uploading = false;
  double _pct       = 0;
  String? _fileName;

  final _linkCtrl  = TextEditingController();
  final _titleCtrl = TextEditingController();
  bool _savingLink = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _linkCtrl.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAndUpload() async {
    final picked = await pickFileForUpload(['pdf','png','jpg','jpeg','pptx','docx']);
    if (picked == null) return;

    final bytes = picked.bytes;
    final fileName = picked.name;
    final ext = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase() : '';

    if (bytes.length > 100 * 1024 * 1024) {
      _snack('Tối đa 100MB', error: true);
      return;
    }

    setState(() { _uploading = true; _pct = 0; _fileName = fileName; });
    try {
      final path = 'sessions/${widget.sessionId}/docs/'
          '${DateTime.now().millisecondsSinceEpoch}_$fileName';
      final storageRef = FirebaseStorage.instance.ref(path);
      final task = storageRef.putData(bytes,
          SettableMetadata(contentType: _mime(ext)));
      task.snapshotEvents.listen((s) {
        if (mounted) setState(
                () => _pct = s.bytesTransferred / s.totalBytes);
      });
      await task;
      final url = await storageRef.getDownloadURL();
      final user = ref.read(authStateStreamProvider).value;
      await ref.read(firebaseFirestoreProvider)
          .collection(FirestorePaths.sessions)
          .doc(widget.sessionId)
          .collection('documents')
          .add({
        'name': fileName, 'extension': ext, 'size': bytes.length,
        'downloadUrl': url, 'storagePath': path,
        'uploadedBy': user?.id, 'uploadedByName': user?.displayName,
        'uploadedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        Navigator.pop(context);
        _snack('Đã tải lên "$fileName"');
      }
    } catch (e) {
      _snack('Lỗi: $e', error: true);
    } finally {
      if (mounted) setState(
              () { _uploading = false; _pct = 0; _fileName = null; });
    }
  }

  Future<void> _saveLink() async {
    final url = _linkCtrl.text.trim();
    if (url.isEmpty) { _snack('Nhập link tài liệu', error: true); return; }
    if (!url.startsWith('http')) {
      _snack('Link phải bắt đầu bằng https://', error: true);
      return;
    }
    setState(() => _savingLink = true);
    try {
      final user = ref.read(authStateStreamProvider).value;
      final name = _titleCtrl.text.trim().isEmpty
          ? _autoName(url) : _titleCtrl.text.trim();
      await ref.read(firebaseFirestoreProvider)
          .collection(FirestorePaths.sessions)
          .doc(widget.sessionId)
          .collection('documents')
          .add({
        'name': name, 'extension': 'link', 'size': 0,
        'downloadUrl': url, 'storagePath': null,
        'uploadedBy': user?.id, 'uploadedByName': user?.displayName,
        'uploadedAt': FieldValue.serverTimestamp(),
      });
      if (mounted) { Navigator.pop(context); _snack('Đã lưu tài liệu'); }
    } catch (e) {
      setState(() => _savingLink = false);
      _snack('Lỗi: $e', error: true);
    }
  }

  String _autoName(String url) {
    if (url.contains('youtube.com') || url.contains('youtu.be'))
      return 'Video YouTube';
    if (url.contains('drive.google.com')) return 'Google Drive';
    if (url.contains('docs.google.com')) return 'Google Docs/Slides';
    if (url.contains('.pdf')) return 'File PDF';
    return 'Tài liệu';
  }

  static String _mime(String ext) => switch (ext) {
    'pdf'  => 'application/pdf',
    'png'  => 'image/png',
    'jpg' || 'jpeg' => 'image/jpeg',
    'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    _ => 'application/octet-stream',
  };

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
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        left: 20, right: 20, top: 16,
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Center(child: Container(
          width: 40, height: 4,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(color: AppColors.border,
              borderRadius: BorderRadius.circular(2)),
        )),
        Row(children: [
          const Icon(Icons.attach_file, color: AppColors.primary, size: 18),
          const SizedBox(width: 8),
          Expanded(child: Text('Thêm tài liệu — ${widget.sessionTitle}',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              maxLines: 1, overflow: TextOverflow.ellipsis)),
        ]),
        const SizedBox(height: 4),
        const Text('Tài liệu dùng được trong lớp học và trang chi tiết',
            style: TextStyle(fontSize: 11, color: AppColors.textSub)),
        const SizedBox(height: 12),
        TabBar(
          controller: _tabs,
          tabs: const [
            Tab(icon: Icon(Icons.upload_file, size: 16), text: 'Tải file lên'),
            Tab(icon: Icon(Icons.link, size: 16), text: 'Thêm link'),
          ],
          labelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 160,
          child: TabBarView(controller: _tabs, children: [
            _buildUploadTab(),
            _buildLinkTab(),
          ]),
        ),
      ]),
    );
  }

  Widget _buildUploadTab() {
    if (_uploading) {
      return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (_fileName != null)
          Text(_fileName!, style: const TextStyle(fontSize: 12),
              maxLines: 1, overflow: TextOverflow.ellipsis),
        const SizedBox(height: 10),
        ClipRRect(borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: _pct, minHeight: 6,
                backgroundColor: AppColors.border,
                valueColor: const AlwaysStoppedAnimation(AppColors.primary))),
        const SizedBox(height: 6),
        Text('${(_pct * 100).round()}%',
            style: const TextStyle(fontSize: 12, color: AppColors.textSub)),
      ]);
    }
    return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Text('PDF, Ảnh, PowerPoint, Word  •  Tối đa 100MB',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: AppColors.textSub)),
      const SizedBox(height: 12),
      GestureDetector(
        onTap: _uploading ? null : _pickAndUpload,
        child: Container(
          width: double.infinity, height: 64,
          decoration: BoxDecoration(
            border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.5), width: 1.5),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.cloud_upload_outlined, size: 22, color: AppColors.primary),
            SizedBox(width: 10),
            Text('Chọn file từ máy tính',
                style: TextStyle(fontSize: 13, color: AppColors.primary,
                    fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    ]);
  }

  Widget _buildLinkTab() {
    return SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          controller: _linkCtrl,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'Link tài liệu *',
            hintText: 'https://drive.google.com/...',
            prefixIcon: Icon(Icons.link_outlined),
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _titleCtrl,
          decoration: const InputDecoration(
            labelText: 'Tên tài liệu (tuỳ chọn)',
            prefixIcon: Icon(Icons.title_outlined),
            isDense: true,
          ),
        ),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: _savingLink ? null : _saveLink,
          child: Container(
            width: double.infinity, height: 40,
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: _savingLink
                  ? const SizedBox(width: 16, height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white))
                  : const Text('Lưu link',
                  style: TextStyle(color: Colors.white,
                      fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ]),
    );
  }
}