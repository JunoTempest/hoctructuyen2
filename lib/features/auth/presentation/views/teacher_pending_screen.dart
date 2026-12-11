import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../widgets/show_submitted_info.dart';

class TeacherPendingScreen extends ConsumerWidget {
  const TeacherPendingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref
        .watch(authStateStreamProvider)
        .value;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trạng thái tài khoản'),
        actions: [
          TextButton(
            onPressed: () => ref.read(authViewModelProvider.notifier).logout(),
            child: const Text('Đăng xuất',
                style: TextStyle(color: AppColors.error)),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80, height: 80,
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.pending_outlined,
                    size: 44, color: AppColors.warning),
              ),
              const SizedBox(height: 20),
              const Text(
                'Tài khoản chưa được kích hoạt',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              const Text(
                'Vui lòng chờ xét duyệt!\nChúng tôi làm việc trong khoảng 1-3 ngày\nkể từ khi bạn nộp hồ sơ.',
                style: TextStyle(fontSize: 15, color: AppColors.textSecondary,
                    height: 1.6),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),
              OutlinedButton.icon(
                onPressed: () => showSubmittedInfo(context, user),
                icon: const Icon(Icons.folder_open_outlined),
                label: const Text('Xem thông tin đã nộp'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}