// lib/features/dashboard/presentation/views/widgets/session_card.dart

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../../app/router/app_router.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../domain/entities/session_summary.dart';

class SessionCard extends StatelessWidget {
  const SessionCard({
    super.key,
    required this.session,
    required this.isTeacher,
  });

  final SessionSummary session;
  final bool isTeacher;

  @override
  Widget build(BuildContext context) {
    final df = DateFormat('HH:mm  dd/MM');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: session.isLive
            ? AppColors.error.withValues(alpha: 0.06)
            : Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: session.isLive
              ? AppColors.error.withValues(alpha: 0.3)
              : Theme.of(context).dividerColor,
        ),
      ),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: (session.isLive ? AppColors.error : AppColors.primary)
                .withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            session.isLive
                ? Icons.radio_button_checked
                : Icons.video_call_outlined,
            color: session.isLive ? AppColors.error : AppColors.primary,
            size: 22,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text(session.title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
                if (session.isLive)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: AppColors.error,
                        borderRadius: BorderRadius.circular(6)),
                    child: const Text('LIVE',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800)),
                  ),
              ]),
              const SizedBox(height: 3),
              Text(
                session.startTime != null
                    ? df.format(session.startTime!)
                    : '--',
                style: const TextStyle(
                    fontSize: 12, color: AppColors.textSub),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (session.canEnter && session.agoraChannel != null)
          ElevatedButton(
            onPressed: () => context.push(
              AppRoutes.classroomPath(session.id),
              extra: {
                'channelName': session.agoraChannel,
                'title': session.title,
                'startTime': session.startTime,
                'isTeacher': isTeacher,
              },
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  session.isLive ? AppColors.error : AppColors.primary,
              minimumSize: const Size(70, 34),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              textStyle: const TextStyle(fontSize: 12),
            ),
            child: Text(session.isLive ? 'Vào ngay' : 'Vào lớp'),
          )
        else
          Text(
            session.canEnter ? 'Sắp bắt đầu' : session.timeUntil(),
            style:
                const TextStyle(fontSize: 11, color: AppColors.textSub),
          ),
      ]),
    );
  }
}
