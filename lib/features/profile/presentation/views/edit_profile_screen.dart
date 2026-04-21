// lib/features/profile/presentation/views/edit_profile_screen.dart
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../../../../core/constants/app_enums.dart';
import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/di/firebase_providers.dart';
import '../../../../core/utils/responsive.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/profile_provider.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});
  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _nameCtrl    = TextEditingController();
  final _bioCtrl     = TextEditingController();
  final _phoneCtrl   = TextEditingController();
  final _subjectCtrl = TextEditingController();
  final _formKey     = GlobalKey<FormState>();

  bool         _loading        = false;
  bool         _uploadingPhoto = false;
  Uint8List?   _localPhotoBytes; // preview ngay khi chọn
  String?      _pendingPhotoUrl; // URL sau khi upload xong

  @override
  void initState() {
    super.initState();
    final user = ref.read(authStateStreamProvider).value;
    if (user != null) {
      _nameCtrl.text    = user.displayName;
      _bioCtrl.text     = user.bio         ?? '';
      _phoneCtrl.text   = user.phoneNumber ?? '';
      _subjectCtrl.text = user.subjects?.join(', ') ?? '';
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose(); _bioCtrl.dispose();
    _phoneCtrl.dispose(); _subjectCtrl.dispose();
    super.dispose();
  }

  // ── Chọn và upload ảnh ngay, không đợi bấm Lưu ──────────────
  Future<void> _pickAndUploadPhoto() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      if (file.bytes == null) return;

      final bytes = file.bytes!;
      if (bytes.length > 5 * 1024 * 1024) {
        _snack('Ảnh tối đa 5MB', error: true); return;
      }

      // Preview ngay lập tức
      setState(() { _localPhotoBytes = bytes; _uploadingPhoto = true; });

      final user = ref.read(authStateStreamProvider).value!;
      final ext  = (file.extension ?? 'jpg').toLowerCase();
      final path = 'avatars/${user.id}/avatar.$ext';

      // Upload lên Storage
      final storRef = FirebaseStorage.instance.ref(path);
      await storRef.putData(bytes,
          SettableMetadata(contentType: 'image/$ext'));
      final url = await storRef.getDownloadURL();

      // Cập nhật Firestore ngay — KHÔNG reload app, chỉ invalidate provider
      await ref.read(firebaseFirestoreProvider)
          .collection(FirestorePaths.users)
          .doc(user.id)
          .update({'photoUrl': url});

      // Invalidate để authStateStreamProvider tự refresh từ Firestore
      ref.invalidate(authStateStreamProvider);

      setState(() { _pendingPhotoUrl = url; _uploadingPhoto = false; });
      _snack('✅ Đã cập nhật ảnh đại diện');
    } catch (e) {
      setState(() => _uploadingPhoto = false);
      _snack('Lỗi: $e', error: true);
    }
  }

  // ── Lưu thông tin (không động vào ảnh) ──────────────────────
  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final subjects = _subjectCtrl.text.trim().isEmpty
          ? null
          : _subjectCtrl.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();

      await ref.read(profileViewModelProvider.notifier).updateProfile(
        displayName: _nameCtrl.text.trim(),
        bio:         _bioCtrl.text.trim().isEmpty ? null : _bioCtrl.text.trim(),
        subjects:    subjects,
        phoneNumber: _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? AppColors.error : AppColors.success,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateStreamProvider).value;

    ref.listen(profileViewModelProvider, (_, next) {
      switch (next) {
        case ProfileSuccess(:final message):
          _snack(message);
          if (mounted) Navigator.pop(context);
        case ProfileError(:final message):
          _snack(message, error: true);
        default: break;
      }
    });

    if (user == null) return const Scaffold(body: SizedBox());
    final isTeacher = user.isTeacher;
    final color     = user.role.color;

    // Ảnh hiển thị: local preview > pending url > url từ Firestore
    final displayPhoto = _localPhotoBytes != null
        ? MemoryImage(_localPhotoBytes!) as ImageProvider
        : (_pendingPhotoUrl ?? user.photoUrl) != null
        ? NetworkImage(_pendingPhotoUrl ?? user.photoUrl!)
        : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Chỉnh sửa hồ sơ'),
        actions: [
          TextButton(
            onPressed: (_loading || _uploadingPhoto) ? null : _save,
            child: _loading
                ? const SizedBox(width: 20, height: 20,
                child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Lưu',
                style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: SingleChildScrollView(
            padding: Responsive.pagePadding(context),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  // ── Avatar ─────────────────────────────────
                  Center(child: Column(children: [
                    GestureDetector(
                      onTap: _uploadingPhoto ? null : _pickAndUploadPhoto,
                      child: Stack(children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: color, width: 3),
                            boxShadow: [BoxShadow(
                                color: color.withValues(alpha: 0.2),
                                blurRadius: 16, spreadRadius: 2)],
                          ),
                          child: CircleAvatar(
                            radius: 52,
                            backgroundColor: color.withValues(alpha: 0.1),
                            backgroundImage: displayPhoto,
                            child: displayPhoto == null
                                ? Text(user.initials,
                                style: TextStyle(fontSize: 34,
                                    fontWeight: FontWeight.w800, color: color))
                                : null,
                          ),
                        ),
                        // Overlay loading
                        if (_uploadingPhoto)
                          Positioned.fill(child: Container(
                            decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.black.withValues(alpha: 0.4)),
                            child: const Center(
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2),
                            ),
                          )),
                        // Camera icon
                        if (!_uploadingPhoto)
                          Positioned(right: 2, bottom: 2,
                            child: Container(
                              width: 32, height: 32,
                              decoration: BoxDecoration(
                                color: color, shape: BoxShape.circle,
                                border: Border.all(
                                    color: Theme.of(context).scaffoldBackgroundColor,
                                    width: 2),
                              ),
                              child: const Icon(Icons.camera_alt,
                                  color: Colors.white, size: 16),
                            ),
                          ),
                      ]),
                    ),
                    const SizedBox(height: 10),
                    TextButton.icon(
                      onPressed: _uploadingPhoto ? null : _pickAndUploadPhoto,
                      icon: const Icon(Icons.upload_outlined, size: 16),
                      label: Text(_uploadingPhoto
                          ? 'Đang tải lên...' : 'Thay ảnh đại diện'),
                    ),
                  ])),

                  const SizedBox(height: 28),

                  // ── Fields ─────────────────────────────────
                  _FieldLabel('Họ và tên *'),
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.person_outline),
                        hintText: 'Nhập họ và tên'),
                    validator: (v) =>
                    (v == null || v.isEmpty) ? 'Vui lòng nhập tên' : null,
                  ),
                  const SizedBox(height: 16),

                  _FieldLabel('Email'),
                  TextFormField(
                    initialValue: user.email,
                    enabled: false,
                    decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.email_outlined)),
                  ),
                  const SizedBox(height: 16),

                  _FieldLabel('Số điện thoại'),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.phone_outlined),
                        hintText: 'Nhập số điện thoại (tuỳ chọn)'),
                  ),
                  const SizedBox(height: 16),

                  _FieldLabel(isTeacher
                      ? 'Phương pháp dạy học'
                      : 'Giới thiệu bản thân'),
                  TextFormField(
                    controller: _bioCtrl,
                    maxLines: 4,
                    decoration: InputDecoration(
                      hintText: isTeacher
                          ? 'Mô tả phong cách dạy, kinh nghiệm...'
                          : 'Mục tiêu học tập, sở thích...',
                      alignLabelWithHint: true,
                    ),
                  ),

                  if (isTeacher) ...[
                    const SizedBox(height: 16),
                    _FieldLabel('Môn học giảng dạy'),
                    TextFormField(
                      controller: _subjectCtrl,
                      decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.subject),
                          hintText: 'Toán, Lý, Anh văn... (cách nhau bởi dấu phẩy)'),
                    ),
                  ],

                  const SizedBox(height: 32),
                  ElevatedButton(
                    onPressed: (_loading || _uploadingPhoto) ? null : _save,
                    child: _loading
                        ? const SizedBox(width: 20, height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                        : const Text('Lưu thay đổi'),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(text, style: const TextStyle(
        fontSize: 13, fontWeight: FontWeight.w600,
        color: AppColors.textSecondary)),
  );
}