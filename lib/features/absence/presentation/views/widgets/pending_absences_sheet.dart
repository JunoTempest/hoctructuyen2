// lib/features/absence/presentation/views/widgets/pending_absences_sheet.dart
//
// Bottom sheet giáo viên xem và duyệt / từ chối các đơn xin nghỉ.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../../domain/entities/absence_entity.dart';
import '../../providers/absence_provider.dart';

class PendingAbsencesSheet extends ConsumerWidget {
  const PendingAbsencesSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final absencesAsync = ref.watch(pendingAbsencesProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize:     0.4,
      maxChildSize:     0.95,
      expand:           false,
      builder: (_, ctrl) => Column(children: [
        // Handle + title
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
          child: Row(children: [
            Container(
              width: 40, height: 4,
              decoration: BoxDecoration(
                  color: AppColors.textSub.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2)),
            ),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Đơn xin nghỉ chờ duyệt',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: absencesAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error:   (e, _) => Center(child: Text('Lỗi: $e')),
            data: (list) {
              if (list.isEmpty) {
                return const Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.check_circle_outline, size: 48, color: AppColors.success),
                    SizedBox(height: 12),
                    Text('Không có đơn nào chờ duyệt',
                        style: TextStyle(color: AppColors.textSub)),
                  ]),
                );
              }
              return ListView.separated(
                controller:      ctrl,
                padding:         const EdgeInsets.symmetric(vertical: 8),
                itemCount:       list.length,
                separatorBuilder: (_, __) => const Divider(height: 1, indent: 16),
                itemBuilder:     (_, i) => _AbsenceTile(absence: list[i]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _AbsenceTile extends ConsumerWidget {
  const _AbsenceTile({required this.absence});
  final AbsenceEntity absence;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loading = ref.watch(absenceActionsProvider).isLoading;
    final dateStr = absence.sessionTime != null
        ? DateFormat('HH:mm  dd/MM/yyyy').format(absence.sessionTime!)
        : '';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.person_outline, size: 18, color: AppColors.primary),
          const SizedBox(width: 6),
          Text(absence.studentName,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          const Spacer(),
          if (dateStr.isNotEmpty)
            Text(dateStr,
                style: const TextStyle(fontSize: 11, color: AppColors.textSub)),
        ]),
        const SizedBox(height: 4),
        Text('Khóa: ${absence.courseTitle}',
            style: const TextStyle(fontSize: 12, color: AppColors.textSub)),
        const SizedBox(height: 4),
        Text(absence.reason,
            style: const TextStyle(fontSize: 13),
            maxLines: 3,
            overflow: TextOverflow.ellipsis),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: loading ? null : () => _review(ref, context, false),
              style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: AppColors.error)),
              child: const Text('Từ chối'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              onPressed: loading ? null : () => _review(ref, context, true),
              child: const Text('Duyệt'),
            ),
          ),
        ]),
      ]),
    );
  }

  Future<void> _review(WidgetRef ref, BuildContext ctx, bool approved) async {
    final ok = await ref.read(absenceActionsProvider.notifier).reviewAbsence(
      absenceId:   absence.id,
      studentId:   absence.studentId,
      courseTitle: absence.courseTitle,
      approved:    approved,
    );
    if (!ctx.mounted) return;
    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
      content: Text(ok
          ? (approved ? 'Đã duyệt đơn xin nghỉ' : 'Đã từ chối đơn xin nghỉ')
          : 'Thao tác thất bại'),
      backgroundColor: ok
          ? (approved ? AppColors.success : AppColors.warning)
          : AppColors.error,
    ));
  }
}
