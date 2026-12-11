import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mime/mime.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../domain/entities/attachment.dart';

/// Handles all file-system / media interactions.
/// Returns domain [Attachment] objects — no Flutter widgets.
class AttachmentDatasource {
  const AttachmentDatasource();

  static const _uuid = Uuid();

  // ── Image from gallery ─────────────────────────────────────────
  Future<Attachment?> pickImageFromGallery() async {
    final picker = ImagePicker();
    final xFile  = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (xFile == null) return null;
    return _buildAttachment(xFile.path, AttachmentType.image);
  }

  // ── Image from camera ──────────────────────────────────────────
  Future<Attachment?> pickImageFromCamera() async {
    final picker = ImagePicker();
    final xFile  = await picker.pickImage(source: ImageSource.camera, imageQuality: 80);
    if (xFile == null) return null;
    return _buildAttachment(xFile.path, AttachmentType.image);
  }

  // ── Generic file picker ────────────────────────────────────────
  Future<List<Attachment>> pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withData: false,
    );
    if (result == null) return [];
    final attachments = <Attachment>[];
    for (final f in result.files) {
      if (f.path == null) continue;
      attachments.add(await _buildAttachment(f.path!, _typeFromExtension(f.extension ?? '')));
    }
    return attachments;
  }

  // ── Voice file → Attachment (record externally, pass path) ────
  Future<Attachment> buildVoiceAttachment(String audioPath, int durationSec) async {
    final bytes  = await File(audioPath).readAsBytes();
    final b64    = base64Encode(bytes);
    final size   = bytes.length;
    return Attachment(
      id:              _uuid.v4(),
      type:            AttachmentType.voice,
      name:            p.basename(audioPath),
      path:            audioPath,
      mimeType:        'audio/m4a',
      sizeBytes:       size,
      base64Data:      b64,
      durationSeconds: durationSec,
    );
  }

  // ── Helpers ────────────────────────────────────────────────────
  Future<Attachment> _buildAttachment(String filePath, AttachmentType type) async {
    final file  = File(filePath);
    final bytes = await file.readAsBytes();
    final b64   = base64Encode(bytes);
    final mime  = lookupMimeType(filePath) ?? 'application/octet-stream';

    return Attachment(
      id:         _uuid.v4(),
      type:       type,
      name:       p.basename(filePath),
      path:       filePath,
      mimeType:   mime,
      sizeBytes:  bytes.length,
      base64Data: b64,
    );
  }

  AttachmentType _typeFromExtension(String ext) {
    switch (ext.toLowerCase()) {
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'gif':
      case 'webp': return AttachmentType.image;
      case 'pdf':  return AttachmentType.pdf;
      case 'docx':
      case 'doc':  return AttachmentType.docx;
      case 'txt':  return AttachmentType.txt;
      case 'xlsx':
      case 'xls':  return AttachmentType.excel;
      case 'pptx':
      case 'ppt':  return AttachmentType.ppt;
      default:     return AttachmentType.file;
    }
  }
  /// Public wrapper used by repository for a path whose type must be inferred.
  Future<Attachment> buildFromPath(String filePath) {
    final ext = filePath.split('.').last;
    return _buildAttachment(filePath, _typeFromExtension(ext));
  }
}

