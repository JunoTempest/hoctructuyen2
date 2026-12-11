import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../app/theme/app_theme.dart';
import '../../domain/entities/attachment.dart';
import 'attachment_preview.dart';

class InputBar extends StatelessWidget {
  const InputBar({
    super.key,
    required this.controller,
    required this.isSending,
    required this.inputBg,
    required this.border,
    required this.textMain,
    required this.textSub,
    required this.pendingAttachments,
    required this.onSend,
    required this.onStop,
    required this.onPickImage,
    required this.onPickCamera,
    required this.onPickFile,
    required this.onPickVoice,
    required this.onRemoveAttachment,
  });

  final TextEditingController controller;
  final bool                  isSending;
  final Color                 inputBg, border, textMain, textSub;
  final List<Attachment>      pendingAttachments;
  final VoidCallback          onSend;
  final VoidCallback          onStop;
  final VoidCallback          onPickImage;
  final VoidCallback          onPickCamera;
  final VoidCallback          onPickFile;
  final VoidCallback          onPickVoice;
  final void Function(String) onRemoveAttachment;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      color: inputBg,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Divider(height: 1, color: border),

          // ── Pending attachments tray ──────────────────────
          if (pendingAttachments.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: AttachmentPreview(
                attachments: pendingAttachments,
                onRemove:    onRemoveAttachment,
              ),
            ),

          // ── Text input row ────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Attachment icon button
                _AttachPopup(
                  border:          border,
                  onPickImage:     onPickImage,
                  onPickCamera:    onPickCamera,
                  onPickFile:      onPickFile,
                  onPickVoice:     onPickVoice,
                ),
                const SizedBox(width: 8),

                // Text field
                Expanded(
                  child: Container(
                    constraints: const BoxConstraints(maxHeight: 120),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkSurfaceVariant
                          : AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(14),
                      border:       Border.all(color: border),
                    ),
                    child: TextField(
                      controller:      controller,
                      maxLines:        null,
                      textInputAction: TextInputAction.newline,
                      style: GoogleFonts.inter(fontSize: 14, color: textMain),
                      decoration: InputDecoration(
                        hintText: 'Nhập câu hỏi của bạn...',
                        hintStyle: GoogleFonts.inter(
                            fontSize: 14, color: textSub),
                        border:              InputBorder.none,
                        enabledBorder:       InputBorder.none,
                        focusedBorder:       InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        isDense: true,
                      ),
                      onSubmitted: isSending ? null : (_) => onSend(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Send / Stop button
                GestureDetector(
                  onTap: isSending ? onStop : onSend,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: 44, height: 44,
                    decoration: BoxDecoration(
                      gradient: isSending
                          ? null
                          : const LinearGradient(
                              colors: [AppColors.primary, AppColors.primaryDark],
                              begin: Alignment.topLeft,
                              end:   Alignment.bottomRight,
                            ),
                      color: isSending
                          ? Colors.grey.withValues(alpha: 0.3)
                          : null,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isSending ? Icons.stop_rounded : Icons.send_rounded,
                      color: Colors.white,
                      size:  18,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Disclaimer
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'AI có thể mắc lỗi — hãy kiểm tra thông tin quan trọng',
              style: GoogleFonts.inter(fontSize: 10, color: textSub),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Attachment popup menu ─────────────────────────────────────────

class _AttachPopup extends StatelessWidget {
  const _AttachPopup({
    required this.border,
    required this.onPickImage,
    required this.onPickCamera,
    required this.onPickFile,
    required this.onPickVoice,
  });

  final Color         border;
  final VoidCallback  onPickImage, onPickCamera, onPickFile, onPickVoice;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.attach_file_rounded,
          color: AppColors.primary, size: 22),
      color: const Color(0xFF1e293b),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12)),
      onSelected: (v) {
        switch (v) {
          case 'gallery': onPickImage();  break;
          case 'camera':  onPickCamera(); break;
          case 'file':    onPickFile();   break;
          case 'voice':   onPickVoice();  break;
        }
      },
      itemBuilder: (_) => [
        _item('gallery', Icons.photo_library_rounded,  'Thư viện ảnh'),
        _item('camera',  Icons.camera_alt_rounded,     'Chụp ảnh'),
        _item('file',    Icons.folder_open_rounded,    'Chọn file'),
        _item('voice',   Icons.mic_rounded,            'Ghi âm'),
      ],
    );
  }

  PopupMenuItem<String> _item(String v, IconData icon, String label) =>
      PopupMenuItem(
        value: v,
        child: Row(children: [
          Icon(icon, color: AppColors.primary, size: 18),
          const SizedBox(width: 10),
          Text(label,
              style: const TextStyle(color: Colors.white70, fontSize: 13)),
        ]),
      );
}
