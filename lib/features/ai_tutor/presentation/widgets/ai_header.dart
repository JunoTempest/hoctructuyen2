import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/theme/app_theme.dart';

class AiHeader extends StatelessWidget {
  const AiHeader({
    super.key,
    required this.headerBg,
    required this.border,
    required this.textMain,
    required this.textSub,
    required this.title,
    this.onMenu,
    this.onNewChat,
  });

  final Color          headerBg, border, textMain, textSub;
  final String         title;
  final VoidCallback?  onMenu;
  final VoidCallback?  onNewChat;

  @override
  Widget build(BuildContext context) {
    // Dùng textMain thay vì hardcode white — tự thích nghi dark/light
    final iconColor    = textMain.withValues(alpha: 0.75);
    final iconColorDim = textMain.withValues(alpha: 0.5);

    return Container(
      color: headerBg,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 16, 12, 14),
            child: Row(children: [
              IconButton(
                icon: Icon(Icons.menu_rounded, color: iconColor, size: 22),
                onPressed: onMenu,
                tooltip: 'Lịch sử hội thoại',
              ),

              Container(
                width: 38, height: 38,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.secondary],
                    begin:  Alignment.topLeft,
                    end:    Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.auto_awesome,
                    color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: textMain),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Row(children: [
                      Container(
                        width:  7, height: 7,
                        margin: const EdgeInsets.only(right: 5),
                        decoration: const BoxDecoration(
                            color: AppColors.success,
                            shape: BoxShape.circle),
                      ),
                      Text('Đang hoạt động',
                          style: GoogleFonts.inter(
                              fontSize: 11, color: textSub)),
                    ]),
                  ],
                ),
              ),

              if (onNewChat != null)
                IconButton(
                  icon: Icon(Icons.add_comment_outlined,
                      color: iconColorDim, size: 20),
                  onPressed: onNewChat,
                  tooltip: 'Hội thoại mới',
                ),
            ]),
          ),
          Divider(height: 1, color: border),
        ],
      ),
    );
  }
}