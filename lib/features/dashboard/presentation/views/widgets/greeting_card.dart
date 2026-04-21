// lib/features/dashboard/presentation/views/widgets/greeting_card.dart

import 'package:flutter/material.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../../../auth/domain/entities/user_entity.dart';

class GreetingCard extends StatelessWidget {
  const GreetingCard({super.key, required this.user});
  final UserEntity user;

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final greeting =
        hour < 12 ? 'Chào buổi sáng' : hour < 18 ? 'Chào buổi chiều' : 'Chào buổi tối';
    final emoji = hour < 12 ? '🌤️' : hour < 18 ? '☀️' : '🌙';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$greeting $emoji',
                  style: const TextStyle(fontSize: 13, color: Colors.white70)),
              const SizedBox(height: 4),
              Text(user.displayName,
                  style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Colors.white),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        const Text('🎓', style: TextStyle(fontSize: 40)),
      ]),
    );
  }
}
