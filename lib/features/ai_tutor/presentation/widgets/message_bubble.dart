import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/theme/app_theme.dart';
import '../../domain/entities/ai_message.dart';
import 'attachment_preview.dart';
import 'markdown_message.dart';
import 'typing_indicator.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.msg,
    required this.isDark,
    required this.border,
    required this.textMain,
    required this.textSub,
    this.onRetry,
  });

  final AiMessage      msg;
  final bool           isDark;
  final Color          border, textMain, textSub;
  final VoidCallback?  onRetry;

  @override
  Widget build(BuildContext context) {
    final isUser = msg.isUser;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          // ── AI avatar ────────────────────────────────────
          if (!isUser) ...[
            Container(
              width: 30, height: 30,
              margin: const EdgeInsets.only(right: 8, bottom: 2),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.secondary],
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.auto_awesome,
                  color: Colors.white, size: 14),
            ),
          ],

          // ── Bubble ───────────────────────────────────────
          Flexible(
            child: GestureDetector(
              onLongPress: () {
                if (msg.content.isNotEmpty) {
                  Clipboard.setData(ClipboardData(text: msg.content));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Đã sao chép')),
                  );
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isUser
                      ? AppColors.primary
                      : (isDark
                          ? AppColors.darkSurfaceVariant
                          : Colors.white),
                  borderRadius: BorderRadius.only(
                    topLeft:     const Radius.circular(16),
                    topRight:    const Radius.circular(16),
                    bottomLeft:  Radius.circular(isUser ? 16 : 4),
                    bottomRight: Radius.circular(isUser ? 4 : 16),
                  ),
                  border: isUser ? null : Border.all(color: border),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 1)),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Attachments
                    if (msg.hasAttachments) ...[
                      AttachmentPreview(
                          attachments: msg.attachments, isUser: isUser),
                      if (msg.content.isNotEmpty)
                        const SizedBox(height: 8),
                    ],

                    // Content
                    if (msg.isLoading)
                      const TypingIndicator()
                    else if (isUser)
                      SelectableText(
                        msg.content,
                        style: GoogleFonts.inter(
                            fontSize: 14,
                            height: 1.5,
                            color: Colors.white),
                      )
                    else
                      MarkdownMessage(data: msg.content, isUser: false),

                    // Retry button for failed AI messages
                    if (!isUser &&
                        !msg.isLoading &&
                        msg.content.startsWith('❌') &&
                        onRetry != null) ...[
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: onRetry,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.refresh_rounded,
                                color: textSub, size: 14),
                            const SizedBox(width: 4),
                            Text('Thử lại',
                                style: GoogleFonts.inter(
                                    fontSize: 12, color: textSub)),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          if (isUser) const SizedBox(width: 4),
        ],
      ),
    );
  }
}
