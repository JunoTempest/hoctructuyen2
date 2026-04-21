// lib/features/dashboard/presentation/views/widgets/stats_row.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../../../auth/domain/entities/user_entity.dart';
import '../../providers/dashboard_provider.dart';

class StatsRow extends ConsumerWidget {
  const StatsRow({super.key, required this.user});
  final UserEntity user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(dashboardStatsProvider);
    return statsAsync.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, __) => const SizedBox.shrink(),
      data: (stats) {
        final items = <_StatItem>[
          _StatItem(
            Icons.video_call_outlined,
            '${stats.completedSessions}',
            user.isTeacher ? 'Buổi đã dạy' : 'Buổi đã học',
            AppColors.primary,
          ),
          _StatItem(
            Icons.menu_book_outlined,
            '${stats.activeCourses}',
            'Khóa đang học',
            AppColors.success,
          ),
          if (user.isTeacher && stats.totalStudents != null)
            _StatItem(
              Icons.people_outline,
              '${stats.totalStudents}',
              'Học sinh',
              AppColors.info,
            ),
        ];
        return Row(
          children: items
              .map((s) => Expanded(
                    child: Container(
                      margin: const EdgeInsets.only(right: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: s.color.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: s.color.withValues(alpha: 0.2)),
                      ),
                      child: Column(children: [
                        Icon(s.icon, color: s.color, size: 22),
                        const SizedBox(height: 6),
                        Text(s.value,
                            style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: s.color)),
                        Text(s.label,
                            style: const TextStyle(
                                fontSize: 10, color: AppColors.textSub),
                            textAlign: TextAlign.center),
                      ]),
                    ),
                  ))
              .toList(),
        );
      },
    );
  }
}

class _StatItem {
  const _StatItem(this.icon, this.value, this.label, this.color);
  final IconData icon;
  final String value, label;
  final Color color;
}
