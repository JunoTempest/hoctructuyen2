import '../../domain/entities/attachment.dart';

/// Stateless JSON ↔ domain converter. Does NOT extend Attachment.
class AttachmentModel {
  const AttachmentModel._();

  static Attachment fromJson(Map<String, dynamic> json) => Attachment(
    id:              json['id'] as String,
    type:            AttachmentType.values.byName(json['type'] as String),
    name:            json['name'] as String,
    path:            json['path'] as String,
    mimeType:        json['mimeType'] as String?,
    sizeBytes:       json['sizeBytes'] as int?,
    durationSeconds: json['durationSeconds'] as int?,
  );

  static Map<String, dynamic> toJson(Attachment a) => {
    'id':   a.id,
    'type': a.type.name,
    'name': a.name,
    'path': a.path,
    if (a.mimeType        != null) 'mimeType':        a.mimeType,
    if (a.sizeBytes       != null) 'sizeBytes':       a.sizeBytes,
    if (a.durationSeconds != null) 'durationSeconds': a.durationSeconds,
  };
}