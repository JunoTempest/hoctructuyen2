// lib/features/dashboard/presentation/views/widgets/notif_tile.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../../domain/entities/notification_entity.dart';
import '../../providers/dashboard_provider.dart';

class NotifTile extends StatelessWidget {
  const NotifTile({super.key, required this.notif, required this.ref});
  final NotificationEntity notif;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final date = notif.createdAt != null
        ? DateFormat('HH:mm  dd/MM').format(notif.createdAt!)
        : '';
    final icon = _iconFor(notif.type);
    final color = _colorFor(notif.type);

    return InkWell(
      onTap: () {
        if (!notif.read) {
          ref
              .read(markNotificationsReadProvider)
              .markOne(notif.id);
        }
      },
      child: Container(
        color: notif.read
            ? Colors.transparent
            : AppColors.primary.withValues(alpha: 0.05),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(notif.title,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: notif.read
                                ? FontWeight.w500
                                : FontWeight.w700)),
                  ),
                  if (!notif.read)
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                          color: AppColors.primary, shape: BoxShape.circle),
                    ),
                ]),
                if (notif.body.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(notif.body,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSub),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis),
                ],
                const SizedBox(height: 4),
                Text(date,
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textSub)),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  IconData _iconFor(String type) => switch (type) {
        'accountActivated' => Icons.verified_user_outlined,
        'courseApproved' => Icons.school_outlined,
        'classReminder' => Icons.alarm_outlined,
        'studentAbsent' => Icons.person_off_outlined,
        'newEnrollment' => Icons.person_add_outlined,
        'paymentReceived' => Icons.payments_outlined,
        _ => Icons.notifications_outlined,
      };

  Color _colorFor(String type) => switch (type) {
        'paymentReceived' => AppColors.success,
        'classReminder' => AppColors.warning,
        'accountActivated' => AppColors.info,
        _ => AppColors.primary,
      };
}
