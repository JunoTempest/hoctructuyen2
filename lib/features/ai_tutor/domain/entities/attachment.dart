import 'package:flutter/foundation.dart';

/// Type of attachment a user can send
enum AttachmentType {
  image,  // jpg, png, gif, webp
  pdf,
  docx,
  txt,
  excel,  // xlsx, xls
  ppt,    // pptx, ppt
  voice,  // recorded audio
  file,   // any other file
}

@immutable
class Attachment {
  const Attachment({
    required this.id,
    required this.type,
    required this.name,
    required this.path,
    this.mimeType,
    this.sizeBytes,
    this.base64Data,
    this.durationSeconds, // for voice
    this.thumbnailPath,   // for image
  });

  final String id;
  final AttachmentType type;
  final String name;
  final String path;
  final String? mimeType;
  final int? sizeBytes;
  final String? base64Data;
  final int? durationSeconds;
  final String? thumbnailPath;

  bool get isImage => type == AttachmentType.image;
  bool get isVoice => type == AttachmentType.voice;
  bool get isPdf   => type == AttachmentType.pdf;

  String get sizeLabel {
    if (sizeBytes == null) return '';
    if (sizeBytes! < 1024) return '${sizeBytes}B';
    if (sizeBytes! < 1024 * 1024) return '${(sizeBytes! / 1024).toStringAsFixed(1)}KB';
    return '${(sizeBytes! / (1024 * 1024)).toStringAsFixed(1)}MB';
  }

  Attachment copyWith({
    String? id,
    AttachmentType? type,
    String? name,
    String? path,
    String? mimeType,
    int? sizeBytes,
    String? base64Data,
    int? durationSeconds,
    String? thumbnailPath,
  }) {
    return Attachment(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      path: path ?? this.path,
      mimeType: mimeType ?? this.mimeType,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      base64Data: base64Data ?? this.base64Data,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      thumbnailPath: thumbnailPath ?? this.thumbnailPath,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Attachment && id == other.id;

  @override
  int get hashCode => id.hashCode;
}
