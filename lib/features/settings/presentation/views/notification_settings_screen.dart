// lib/features/settings/presentation/views/notification_settings_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../../../../features/auth/domain/entities/user_entity.dart';
import '../providers/settings_provider.dart';

class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key, required this.user});
  final UserEntity user;

  static const _items = [
    _NotifItem('accountActivated', 'Tài khoản được kích hoạt',
        'Thông báo khi Admin duyệt tài khoản',
        Icons.verified_user_outlined, teacherOnly: false),
    _NotifItem('courseApproved', 'Khóa học được duyệt',
        'Kết quả xét duyệt khóa học từ Admin',
        Icons.school_outlined, teacherOnly: false),
    _NotifItem('classReminder', 'Nhắc lớp học sắp bắt đầu',
        '15 phút trước giờ học',
        Icons.alarm_outlined, teacherOnly: false),
    _NotifItem('studentAbsent', 'Học sinh xin nghỉ',
        'Khi học sinh báo nghỉ buổi học',
        Icons.person_off_outlined, teacherOnly: true),
    _NotifItem('absenceApproval', 'Duyệt nghỉ phép',
        'Xác nhận hoặc từ chối nghỉ phép',
        Icons.fact_check_outlined, teacherOnly: true),
    _NotifItem('newEnrollment', 'Học sinh đăng ký mới',
        'Khi có học sinh đăng ký khóa học',
        Icons.person_add_outlined, teacherOnly: true),
    _NotifItem('paymentReceived', 'Nhận thanh toán',
        'Khi Admin chuyển tiền về tài khoản',
        Icons.payments_outlined, teacherOnly: true),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs   = ref.watch(notifPrefsProvider);
    final visible = _items.where((e) => !e.teacherOnly || user.isTeacher).toList();
    final allOn   = visible.every((e) => prefs[e.key] ?? true);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Thông báo'),
        actions: [
          TextButton(
            onPressed: () =>
                ref.read(notifPrefsProvider.notifier).setAll(!allOn),
            child: Text(
              allOn ? 'Tắt tất cả' : 'Bật tất cả',
              style: const TextStyle(color: AppColors.primary),
            ),
          ),
        ],
      ),
      body: ListView(children: [
        // Info banner
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.2)),
          ),
          child: Row(children: [
            const Icon(Icons.notifications_active_outlined,
                color: AppColors.primary, size: 20),
            const SizedBox(width: 10),
            const Expanded(child: Text(
              'Tuỳ chỉnh loại thông báo bạn muốn nhận.',
              style: TextStyle(fontSize: 12, color: AppColors.primary),
            )),
          ]),
        ),

        // Toggle list
        ...visible.map((item) {
          final enabled = prefs[item.key] ?? true;
          return Column(children: [
            ListTile(
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              leading: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 40, height: 40,
                decoration: BoxDecoration(
                  color: enabled
                      ? AppColors.primary.withValues(alpha: 0.12)
                      : Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(item.icon, size: 20,
                    color: enabled ? AppColors.primary : AppColors.textSub),
              ),
              title: Text(item.title,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: enabled ? null : AppColors.textSub)),
              subtitle: Text(item.subtitle,
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSub)),
              trailing: Switch(
                value: enabled,
                onChanged: (_) =>
                    ref.read(notifPrefsProvider.notifier).toggle(item.key),
              ),
              onTap: () =>
                  ref.read(notifPrefsProvider.notifier).toggle(item.key),
            ),
            const Divider(height: 1, indent: 72),
          ]);
        }),
        const SizedBox(height: 32),
      ]),
    );
  }
}

class _NotifItem {
  const _NotifItem(
    this.key,
    this.title,
    this.subtitle,
    this.icon, {
    required this.teacherOnly,
  });
  final String   key, title, subtitle;
  final IconData icon;
  final bool     teacherOnly;
}
