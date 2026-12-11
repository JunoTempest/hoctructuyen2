import 'package:flutter/material.dart';

import '../../../../app/theme/app_theme.dart';
import '../../domain/entities/user_entity.dart';

void showSubmittedInfo(BuildContext ctx, UserEntity? user) {
  showModalBottomSheet(
    context: ctx,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(20),
      ),
    ),
    builder: (_) => DraggableScrollableSheet(
      initialChildSize: 0.6,
      maxChildSize: 0.9,
      minChildSize: 0.4,
      expand: false,
      builder: (_, sc) => ListView(
        controller: sc,
        padding: const EdgeInsets.all(24),
        children: [

          const Text(
            'Hồ sơ đã nộp',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 16),

          if (user != null) ...[

            _InfoRow('Họ tên', user.displayName),
            _InfoRow('Email', user.email),
            _InfoRow('SĐT', user.phoneNumber ?? 'Chưa cập nhật',),
            _InfoRow('CCCD mặt trước', user.teacher?.cccdFrontUrl != null
                  ? '✅ Đã tải lên'
                  : '❌ Chưa có',
            ),
            _InfoRow('CCCD mặt sau', user.teacher?.cccdBackUrl != null
                  ? '✅ Đã tải lên'
                  : '❌ Chưa có',
            ),
            _InfoRow('Bằng cấp / Thẻ SV', (user.teacher?.degreeUrls?.isNotEmpty == true || user.teacher?.studentCardUrl != null)
                  ? '✅ Đã tải lên'
                  : '❌ Chưa có',
            ),
          ],

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.info.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              '📌 Thông tin đã nộp không thể chỉnh sửa. Nếu có sai sót, vui lòng liên hệ hỗ trợ.',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.info,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _InfoRow(String label, String value) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [

      SizedBox(
        width: 140,
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: AppColors.textSub,
          ),
        ),
      ),

      Expanded(
        child: Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    ],
  ),
);