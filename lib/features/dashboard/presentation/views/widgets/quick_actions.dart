// lib/features/dashboard/presentation/views/widgets/quick_actions.dart

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/app_router.dart';
import '../../../../../app/theme/app_theme.dart';
import '../../../../auth/domain/entities/user_entity.dart';

class QuickActions extends StatelessWidget {
  const QuickActions({super.key, required this.user});
  final UserEntity user;

  @override
  Widget build(BuildContext context) {
    final items = user.isTeacher
        ? <_QAItem>[
            _QAItem(Icons.menu_book_outlined, 'Khóa học', AppColors.success,
                () => context.go(AppRoutes.teacherCourses)),
            _QAItem(Icons.history_outlined, 'Lịch sử dạy', AppColors.info,
                () => context.go(AppRoutes.history)),
            _QAItem(Icons.person_outline, 'Hồ sơ', AppColors.secondary,
                () => context.go(AppRoutes.profile)),
            _QAItem(Icons.settings_outlined, 'Cài đặt',
                AppColors.textSecondary, () => context.go(AppRoutes.settings)),
          ]
        : <_QAItem>[
            _QAItem(Icons.explore_outlined, 'Tìm khóa học', AppColors.success,
                () => context.go(AppRoutes.courses)),
            _QAItem(Icons.history_outlined, 'Lịch sử học', AppColors.info,
                () => context.go(AppRoutes.history)),
            _QAItem(Icons.person_outline, 'Hồ sơ', AppColors.secondary,
                () => context.go(AppRoutes.profile)),
            _QAItem(Icons.settings_outlined, 'Cài đặt',
                AppColors.textSecondary, () => context.go(AppRoutes.settings)),
          ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Truy cập nhanh',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 4,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          children: items
              .map((item) => GestureDetector(
                    onTap: item.onTap,
                    child: Column(children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: item.color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(item.icon, color: item.color, size: 24),
                      ),
                      const SizedBox(height: 6),
                      Text(item.label,
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textSecondary),
                          textAlign: TextAlign.center,
                          maxLines: 2),
                    ]),
                  ))
              .toList(),
        ),
      ],
    );
  }
}

class _QAItem {
  const _QAItem(this.icon, this.label, this.color, this.onTap);
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
}
