// lib/features/sessions/presentation/views/widgets/edit_title_sheet.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../providers/session_detail_provider.dart';

class EditTitleSheet extends ConsumerStatefulWidget {
  const EditTitleSheet({
    super.key,
    required this.sessionId,
    required this.currentTitle,
  });

  final String sessionId;
  final String currentTitle;

  @override
  ConsumerState<EditTitleSheet> createState() => _EditTitleSheetState();
}

class _EditTitleSheetState extends ConsumerState<EditTitleSheet> {
  late final TextEditingController _ctrl;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.currentTitle);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final val = _ctrl.text.trim();
    if (val.isEmpty) return;
    setState(() => _loading = true);
    try {
      await ref.read(updateSessionTitleProvider).call(
            sessionId: widget.sessionId,
            title: val,
          );
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('✅ Đã cập nhật tiêu đề'),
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
          Icon(Icons.drive_file_rename_outline, color: AppColors.primary),
          SizedBox(width: 8),
          Text('Sửa tiêu đề buổi học',
              style:
                  TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 16),
        TextField(
          controller: _ctrl,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Tiêu đề buổi học',
            prefixIcon: Icon(Icons.title_outlined),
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
              label: Text(_loading ? 'Đang lưu...' : 'Lưu tiêu đề'),
            ),
          ),
        ]),
      ]),
    );
  }
}
