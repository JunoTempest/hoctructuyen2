// lib/features/dashboard/presentation/views/widgets/notifications_sheet.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../../../auth/domain/entities/user_entity.dart';
import '../../../../settings/presentation/providers/settings_provider.dart';
import '../../../domain/entities/notification_entity.dart';
import '../../providers/dashboard_provider.dart';
import 'notif_tile.dart';

// Các loại thông báo map với notifPrefs key
const _typeToKey = {
  'accountActivated': 'accountActivated',
  'courseApproved': 'courseApproved',
  'classReminder': 'classReminder',
  'studentAbsent': 'studentAbsent',
  'absenceApproval': 'absenceApproval',
  'newEnrollment': 'newEnrollment',
  'paymentReceived': 'paymentReceived',
};

class NotificationsSheet extends ConsumerWidget {
  const NotificationsSheet({super.key, required this.user});
  final UserEntity user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifsAsync = ref.watch(userNotificationsProvider);
    final prefs = ref.watch(notifPrefsProvider);

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      expand: false,
      builder: (_, ctrl) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 0),
          child: Row(children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: AppColors.textSub.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2)),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
          child: Row(children: [
            const Text('Thông báo',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const Spacer(),
            TextButton(
              onPressed: () => ref
                  .read(markNotificationsReadProvider)
                  .markAll(user.id),
              child: const Text('Đọc tất cả',
                  style: TextStyle(fontSize: 12, color: AppColors.primary)),
            ),
          ]),
        ),
        const Divider(height: 1),
        Expanded(
          child: notifsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Lỗi: $e')),
            data: (all) {
              final filtered = _filterByPrefs(all, prefs);
              if (filtered.isEmpty) {
                return Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.notifications_off_outlined,
                        size: 48, color: AppColors.textSub),
                    const SizedBox(height: 12),
                    const Text('Không có thông báo nào',
                        style: TextStyle(color: AppColors.textSub)),
                  ]),
                );
              }
              return ListView.separated(
                controller: ctrl,
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: filtered.length,
                separatorBuilder: (_, __) =>
                    const Divider(height: 1, indent: 68),
                itemBuilder: (_, i) =>
                    NotifTile(notif: filtered[i], ref: ref),
              );
            },
          ),
        ),
      ]),
    );
  }

  List<NotificationEntity> _filterByPrefs(
      List<NotificationEntity> all, Map<String, bool> prefs) {
    return all.where((n) {
      final key = _typeToKey[n.type];
      if (key == null) return true;
      return prefs[key] ?? true;
    }).toList();
  }
}
