import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/theme/app_theme.dart';
import '../../domain/entities/ai_conversation.dart';

class HistoryDrawer extends StatelessWidget {
  const HistoryDrawer({
    super.key,
    required this.conversations,
    required this.current,
    required this.border,
    required this.onNew,
    required this.onOpen,
    required this.onDelete,
    required this.onDeleteAll,
  });

  final List<AiConversation>         conversations;
  final AiConversation?              current;
  final Color                        border;
  final VoidCallback                 onNew;
  final ValueChanged<AiConversation> onOpen;
  final ValueChanged<String>         onDelete;
  final VoidCallback                 onDeleteAll;

  @override
  Widget build(BuildContext context) {
    final isDark   = Theme.of(context).brightness == Brightness.dark;
    final bg       = isDark ? const Color(0xFF080e1d) : Colors.white;
    final textMain = isDark ? Colors.white            : AppColors.textPrimary;
    final textSub  = isDark ? Colors.white54          : AppColors.textSub;
    final divClr   = isDark
        ? Colors.white.withValues(alpha: 0.07)
        : Colors.black.withValues(alpha: 0.08);

    return Material(
      color: bg,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(children: [
                Container(
                  width: 32, height: 32,
                  decoration: BoxDecoration(
                    color:        AppColors.primary.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.auto_awesome,
                      color: Color(0xFF818cf8), size: 16),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('AI Trợ giảng',
                      style: TextStyle(
                          color:      textMain,
                          fontSize:   15,
                          fontWeight: FontWeight.w700)),
                ),
              ]),
            ),

            // ── New chat button ───────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: GestureDetector(
                onTap: onNew,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color:  AppColors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.4)),
                  ),
                  child: const Row(children: [
                    Icon(Icons.add_rounded,
                        color: Color(0xFF818cf8), size: 18),
                    SizedBox(width: 8),
                    Text('Hội thoại mới',
                        style: TextStyle(
                            color:      Color(0xFF818cf8),
                            fontSize:   13,
                            fontWeight: FontWeight.w600)),
                  ]),
                ),
              ),
            ),

            Divider(color: divClr, height: 1),

            if (conversations.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: Text(
                  'Lịch sử hội thoại',
                  style: TextStyle(
                      color:         textSub,
                      fontSize:      11,
                      fontWeight:    FontWeight.w600,
                      letterSpacing: 0.5),
                ),
              ),

            // ── Conversation list ─────────────────────────────────
            Expanded(
              child: conversations.isEmpty
                  ? Center(
                child: Text('Chưa có hội thoại nào',
                    style: TextStyle(color: textSub, fontSize: 13)),
              )
                  : ListView.builder(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 4),
                itemCount:   conversations.length,
                itemBuilder: (ctx, i) {
                  final conv     = conversations[i];
                  final isActive = conv.id == current?.id;

                  return Dismissible(
                    key: Key(conv.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding:  const EdgeInsets.only(right: 16),
                      decoration: BoxDecoration(
                        color:        Colors.red.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.delete_outline_rounded,
                          color: Colors.red, size: 20),
                    ),
                    onDismissed: (_) => onDelete(conv.id),
                    child: GestureDetector(
                      onTap: () => onOpen(conv),
                      child: Container(
                        margin:  const EdgeInsets.only(bottom: 2),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: isActive
                              ? AppColors.primary.withValues(alpha: 0.18)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: isActive
                              ? Border.all(
                              color: AppColors.primary
                                  .withValues(alpha: 0.4))
                              : null,
                        ),
                        child: Row(children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              children: [
                                Text(
                                  conv.title,
                                  style: TextStyle(
                                    color: isActive
                                        ? const Color(0xFF818cf8)
                                        : textMain,
                                    fontSize:   13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  conv.preview,
                                  style: TextStyle(
                                      color:    textSub,
                                      fontSize: 11),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            conv.timeLabel,
                            style: TextStyle(
                                color:    textSub,
                                fontSize: 10),
                          ),
                        ]),
                      ),
                    ),
                  );
                },
              ),
            ),

            // ── Delete all ────────────────────────────────────────
            if (conversations.isNotEmpty) ...[
              Divider(color: divClr, height: 1),
              GestureDetector(
                onTap: () => _confirmDeleteAll(context),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    Icon(Icons.delete_sweep_outlined,
                        color: textSub, size: 16),
                    const SizedBox(width: 8),
                    Text('Xóa tất cả lịch sử',
                        style: TextStyle(color: textSub, fontSize: 12)),
                  ]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _confirmDeleteAll(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor:
        isDark ? const Color(0xFF1e293b) : Colors.white,
        title: Text('Xóa tất cả?',
            style: TextStyle(
                color: isDark ? Colors.white : AppColors.textPrimary)),
        content: Text(
            'Toàn bộ lịch sử hội thoại sẽ bị xóa.',
            style: TextStyle(
                color: isDark ? Colors.white54 : AppColors.textSub)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Hủy')),
          TextButton(
              onPressed: () {
                Navigator.pop(context);
                onDeleteAll();
              },
              child: const Text('Xóa',
                  style: TextStyle(color: Colors.red))),
        ],
      ),
    );
  }
}