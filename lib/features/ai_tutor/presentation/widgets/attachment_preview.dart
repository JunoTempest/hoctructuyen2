import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../domain/entities/attachment.dart';

/// Shows a row of attachment chips inside a message bubble
/// or in the pending-attachments tray below the input bar.
class AttachmentPreview extends StatelessWidget {
  const AttachmentPreview({
    super.key,
    required this.attachments,
    this.isUser = false,
    this.onRemove,
  });

  final List<Attachment> attachments;
  final bool             isUser;
  final void Function(String id)? onRemove;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: attachments.map((a) => _AttachmentChip(
        attachment: a,
        isUser:     isUser,
        onRemove:   onRemove != null ? () => onRemove!(a.id) : null,
      )).toList(),
    );
  }
}

class _AttachmentChip extends StatelessWidget {
  const _AttachmentChip({
    required this.attachment,
    required this.isUser,
    this.onRemove,
  });

  final Attachment    attachment;
  final bool          isUser;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    if (attachment.isImage && attachment.path.isNotEmpty) {
      return _imageChip(context);
    }
    return _fileChip();
  }

  Widget _imageChip(BuildContext context) => Stack(
        alignment: Alignment.topRight,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              File(attachment.path),
              width:  80,
              height: 80,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _fileChip(),
            ),
          ),
          if (onRemove != null) _removeButton(),
        ],
      );

  Widget _fileChip() => Container(
        constraints: const BoxConstraints(maxWidth: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: isUser
              ? Colors.white.withValues(alpha: 0.15)
              : const Color(0xFF1e293b),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF334155)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_iconForType(attachment.type), size: 16, color: _colorForType(attachment.type)),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                attachment.name,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: isUser ? Colors.white : const Color(0xFFe2e8f0),
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
            if (attachment.sizeBytes != null) ...[
              const SizedBox(width: 4),
              Text(
                attachment.sizeLabel,
                style: const TextStyle(
                    color: Colors.white38, fontSize: 10),
              ),
            ],
            if (onRemove != null) ...[
              const SizedBox(width: 4),
              _removeButton(),
            ],
          ],
        ),
      );

  Widget _removeButton() => GestureDetector(
        onTap: onRemove,
        child: Container(
          width: 18, height: 18,
          decoration: const BoxDecoration(
            color: Colors.red, shape: BoxShape.circle),
          child: const Icon(Icons.close, size: 12, color: Colors.white),
        ),
      );

  IconData _iconForType(AttachmentType t) {
    switch (t) {
      case AttachmentType.image:  return Icons.image_rounded;
      case AttachmentType.pdf:    return Icons.picture_as_pdf_rounded;
      case AttachmentType.docx:   return Icons.description_rounded;
      case AttachmentType.excel:  return Icons.table_chart_rounded;
      case AttachmentType.ppt:    return Icons.slideshow_rounded;
      case AttachmentType.voice:  return Icons.mic_rounded;
      case AttachmentType.txt:
      case AttachmentType.file:   return Icons.insert_drive_file_rounded;
    }
  }

  Color _colorForType(AttachmentType t) {
    switch (t) {
      case AttachmentType.image:  return const Color(0xFF60a5fa);
      case AttachmentType.pdf:    return const Color(0xFFf87171);
      case AttachmentType.docx:   return const Color(0xFF34d399);
      case AttachmentType.excel:  return const Color(0xFF4ade80);
      case AttachmentType.ppt:    return const Color(0xFFfb923c);
      case AttachmentType.voice:  return const Color(0xFFa78bfa);
      case AttachmentType.txt:
      case AttachmentType.file:   return const Color(0xFF94a3b8);
    }
  }
}
