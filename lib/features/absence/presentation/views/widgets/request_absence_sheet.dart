// lib/features/absence/presentation/views/widgets/request_absence_sheet.dart
//
// Bottom sheet học sinh dùng để gửi đơn xin nghỉ 1 buổi học.
// Gọi từ session_detail_screen hoặc bất kỳ màn hình nào có thông tin session.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../providers/absence_provider.dart';

class RequestAbsenceSheet extends ConsumerStatefulWidget {
  const RequestAbsenceSheet({
    super.key,
    required this.sessionId,
    required this.teacherId,
    required this.courseTitle,
    this.sessionTime,
  });

  final String    sessionId;
  final String    teacherId;
  final String    courseTitle;
  final DateTime? sessionTime;

  @override
  ConsumerState<RequestAbsenceSheet> createState() =>
      _RequestAbsenceSheetState();
}

class _RequestAbsenceSheetState extends ConsumerState<RequestAbsenceSheet> {
  final _ctrl = TextEditingController();
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final ok = await ref.read(absenceActionsProvider.notifier).requestAbsence(
      sessionId:   widget.sessionId,
      teacherId:   widget.teacherId,
      courseTitle: widget.courseTitle,
      reason:      _ctrl.text.trim(),
      sessionTime: widget.sessionTime,
    );
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok ? 'Đã gửi đơn xin nghỉ thành công' : 'Gửi thất bại, thử lại'),
      backgroundColor: ok ? AppColors.success : AppColors.error,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final loading = ref.watch(absenceActionsProvider).isLoading;

    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 16, 20, MediaQuery.viewInsetsOf(context).bottom + 24),
      child: Form(
        key: _form,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Handle
          Center(
            child: Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                  color: AppColors.textSub.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Gửi đơn xin nghỉ',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('Khóa học: ${widget.courseTitle}',
              style: const TextStyle(fontSize: 13, color: AppColors.textSub)),
          const SizedBox(height: 16),
          TextFormField(
            controller: _ctrl,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Lý do xin nghỉ...',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Vui lòng nhập lý do' : null,
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: loading ? null : _submit,
              child: loading
                  ? const SizedBox(
                      width: 20, height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2,
                          color: Colors.white))
                  : const Text('Gửi đơn'),
            ),
          ),
        ]),
      ),
    );
  }
}
