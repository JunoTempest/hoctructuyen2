// lib/features/dashboard/presentation/views/widgets/upcoming_sessions_list.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../../../auth/domain/entities/user_entity.dart';
import '../../providers/dashboard_provider.dart';
import 'session_card.dart';

class UpcomingSessionsList extends ConsumerWidget {
  const UpcomingSessionsList({super.key, required this.user});
  final UserEntity user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(upcomingSessionsProvider);
    return async.when(
      loading: () => const SizedBox(
          height: 60, child: Center(child: CircularProgressIndicator())),
      error: (e, _) => Text('Lỗi: $e'),
      data: (sessions) {
        if (sessions.isEmpty) {
          return Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(children: [
              Icon(Icons.calendar_today_outlined,
                  color: AppColors.textSub, size: 20),
              SizedBox(width: 10),
              Text('Không có buổi học nào sắp tới',
                  style: TextStyle(color: AppColors.textSub, fontSize: 13)),
            ]),
          );
        }
        return Column(
          children: sessions
              .map((s) => SessionCard(session: s, isTeacher: user.isTeacher))
              .toList(),
        );
      },
    );
  }
}
