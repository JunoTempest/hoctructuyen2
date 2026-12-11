import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/theme/app_theme.dart';

const _quickPrompts = [
  '📐 Giải thích định lý Pythagore',
  '🧪 Phương trình hóa học cơ bản',
  '📚 Tóm tắt tác phẩm Truyện Kiều',
  '🔢 Cách tính đạo hàm nhanh',
  '🌍 Nguyên nhân Thế chiến II',
  '💡 Mẹo học từ vựng tiếng Anh',
];

class AiEmptyState extends StatelessWidget {
  const AiEmptyState({
    super.key,
    required this.isDark,
    required this.textMain,
    required this.textSub,
    required this.border,
    required this.onPrompt,
  });

  final bool                  isDark;
  final Color                 textMain, textSub, border;
  final ValueChanged<String>  onPrompt;

  @override
  Widget build(BuildContext context) {
    final cardBg =
        isDark ? AppColors.darkSurfaceVariant : Colors.white;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        const SizedBox(height: 12),

        // Greeting card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.primary.withValues(alpha: isDark ? 0.18 : 0.08),
                AppColors.secondary.withValues(alpha: isDark ? 0.12 : 0.05),
              ],
              begin: Alignment.topLeft,
              end:   Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border:       Border.all(
                color: AppColors.primary.withValues(alpha: 0.2)),
          ),
          child: Column(children: [
            ShaderMask(
              shaderCallback: (r) => const LinearGradient(
                colors: [AppColors.primary, AppColors.secondary],
              ).createShader(r),
              child: const Icon(Icons.auto_awesome,
                  size: 40, color: Colors.white),
            ),
            const SizedBox(height: 10),
            Text(
              'Xin chào! Tôi là AI Trợ giảng',
              style: GoogleFonts.inter(
                  fontSize:   16,
                  fontWeight: FontWeight.w700,
                  color:      textMain),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Hỏi bất kỳ câu hỏi học tập nào — tôi sẵn sàng giải thích,\nhướng dẫn và luyện tập cùng bạn.',
              style: GoogleFonts.inter(
                  fontSize: 13, color: textSub, height: 1.5),
              textAlign: TextAlign.center,
            ),
          ]),
        ),

        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            'Gợi ý câu hỏi',
            style: GoogleFonts.inter(
                fontSize:      13,
                fontWeight:    FontWeight.w600,
                color:         textSub,
                letterSpacing: 0.3),
          ),
        ),
        const SizedBox(height: 10),

        // Quick prompts
        ...List.generate(_quickPrompts.length, (i) {
          final p = _quickPrompts[i];
          return GestureDetector(
            onTap: () => onPrompt(p.substring(2).trim()),
            child: Container(
              width:  double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(
                  horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color:        cardBg,
                borderRadius: BorderRadius.circular(12),
                border:       Border.all(color: border),
              ),
              child: Row(children: [
                Text(p.substring(0, 2),
                    style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    p.substring(2).trim(),
                    style: GoogleFonts.inter(
                        fontSize:   13,
                        color:      textMain,
                        fontWeight: FontWeight.w500),
                  ),
                ),
                Icon(Icons.arrow_forward_ios_rounded,
                    size: 12, color: textSub),
              ]),
            ),
          );
        }),
      ]),
    );
  }
}
