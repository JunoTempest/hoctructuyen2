// lib/features/sessions/presentation/views/widgets/edit_note_sheet.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../providers/session_detail_provider.dart';

class EditNoteSheet extends ConsumerStatefulWidget {
  const EditNoteSheet({
    super.key,
    required this.sessionId,
    required this.currentNote,
  });

  final String sessionId;
  final String currentNote;

  @override
  ConsumerState<EditNoteSheet> createState() => _EditNoteSheetState();
}

class _EditNoteSheetState extends ConsumerState<EditNoteSheet> {
  late final TextEditingController _ctrl;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.currentNote);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _loading = true);
    try {
      await ref.read(updateTeacherNoteProvider).call(
            sessionId: widget.sessionId,
            note: _ctrl.text.trim(),
          );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('✅ Đã lưu nhận xét'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Lỗi: $e'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        left: 20,
        right: 20,
        top: 20,
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2)),
          ),
        ),
        const Row(children: [
          Icon(Icons.edit_note_outlined, color: AppColors.primary),
          SizedBox(width: 8),
          Text('Nhận xét buổi học',
              style:
                  TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 4),
        const Text(
          'Học sinh sẽ thấy nhận xét này trong trang chi tiết buổi học',
          style: TextStyle(fontSize: 12, color: AppColors.textSub),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _ctrl,
          maxLines: 5,
          decoration: const InputDecoration(
            labelText: 'Nhận xét của giáo viên',
            hintText:
                'VD: Hôm nay em học tốt, cần luyện thêm phần ngữ pháp...',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 20),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Huỷ'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: ElevatedButton.icon(
              onPressed: _loading ? null : _save,
              icon: _loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.save_outlined),
              label: Text(_loading ? 'Đang lưu...' : 'Lưu nhận xét'),
            ),
          ),
        ]),
      ]),
    );
  }
}
