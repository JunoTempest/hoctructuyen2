// lib/features/sessions/presentation/views/widgets/session_info_card.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/constants/app_enums.dart';

class SessionInfoCard extends StatelessWidget {
  const SessionInfoCard({
    super.key,
    required this.sessionData,
    required this.start,
    required this.end,
    required this.status,
    required this.isTeacher,
  });

  final Map<String, dynamic> sessionData;
  final DateTime? start;
  final DateTime? end;
  final SessionStatus status;
  final bool isTeacher;

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('HH:mm  –  EEE, dd/MM/yyyy', 'vi');
    final dfTime = DateFormat('HH:mm');

    Color statusColor;
    IconData statusIcon;
    switch (status) {
      case SessionStatus.completed:
        statusColor = AppColors.success;
        statusIcon = Icons.check_circle_outline;
      case SessionStatus.ongoing:
        statusColor = AppColors.error;
        statusIcon = Icons.radio_button_checked;
      case SessionStatus.cancelled:
        statusColor = AppColors.textSub;
        statusIcon = Icons.cancel_outlined;
      default:
        statusColor = AppColors.primary;
        statusIcon = Icons.schedule_outlined;
    }

    final teacherName = sessionData['teacherName'] as String? ?? '—';
    final studentName = sessionData['studentName'] as String? ?? '—';
    final subjectName = sessionData['subjectName'] as String?;
    final progressLabel = _progressLabel();
    final type = sessionData['type'] as String? ?? 'single';

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.5)),
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.07),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(children: [
              Icon(statusIcon, color: statusColor, size: 18),
              const SizedBox(width: 8),
              Text(status.label,
                  style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 13)),
              const Spacer(),
              if (progressLabel != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('Buổi $progressLabel',
                      style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700)),
                ),
              if (type == 'single')
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.secondary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('1:1',
                      style: TextStyle(
                          fontSize: 11,
                          color: AppColors.secondary,
                          fontWeight: FontWeight.w700)),
                ),
            ]),
          ),
          const Divider(height: 1),

          // Info rows
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                if (subjectName != null)
                  _InfoRow(
                    icon: Icons.book_outlined,
                    label: 'Môn học',
                    value: subjectName,
                    color: AppColors.primary,
                  ),
                _InfoRow(
                  icon: Icons.calendar_today_outlined,
                  label: 'Ngày',
                  value: start != null ? df.format(start!) : '—',
                  color: AppColors.info,
                ),
                if (start != null && end != null)
                  _InfoRow(
                    icon: Icons.access_time_outlined,
                    label: 'Giờ học',
                    value:
                        '${dfTime.format(start!)}  →  ${dfTime.format(end!)}',
                    color: AppColors.warning,
                  ),
                _InfoRow(
                  icon: Icons.person_outlined,
                  label: 'Giáo viên',
                  value: teacherName,
                  color: AppColors.teacherColor,
                ),
                _InfoRow(
                  icon: Icons.school_outlined,
                  label: 'Học sinh',
                  value: studentName,
                  color: AppColors.studentColor,
                  isLast: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String? _progressLabel() {
    final n = sessionData['sessionNumber'] as int?;
    final t = sessionData['totalSessions'] as int?;
    if (n == null || t == null) return null;
    return '$n/$t';
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.isLast = false,
  });

  final IconData icon;
  final String label, value;
  final Color color;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 12),
      child: Row(children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 80,
          child: Text(label,
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textSub)),
        ),
        Expanded(
          child: Text(value,
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}
