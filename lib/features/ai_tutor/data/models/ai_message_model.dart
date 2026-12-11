import '../../domain/entities/ai_message.dart';
import '../../domain/entities/attachment.dart';
import 'attachment_model.dart';

/// Stateless JSON ↔ domain converter. Does NOT extend AiMessage.
/// This eliminates the copyWith() type mismatch that caused the red-screen crash.
class AiMessageModel {
  const AiMessageModel._();

  static AiMessage fromJson(Map<String, dynamic> json) => AiMessage(
    role:      json['role'] as String,
    content:   json['content'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    attachments: (json['attachments'] as List? ?? [])
        .map((e) => AttachmentModel.fromJson(e as Map<String, dynamic>))
        .toList(),
    isLoading: false,
  );

  static Map<String, dynamic> toJson(AiMessage m) => {
    'role':        m.role,
    'content':     m.content,
    'createdAt':   m.createdAt.toIso8601String(),
    'attachments': m.attachments
        .map(AttachmentModel.toJson)
        .toList(),
  };

  /// Build the Gemini "parts" array for this message.
  static List<Map<String, dynamic>> toGeminiParts(AiMessage m) {
    final parts = <Map<String, dynamic>>[];

    if (m.content.isNotEmpty) {
      parts.add({'text': m.content});
    }

    for (final att in m.attachments) {
      if (att.base64Data != null && att.mimeType != null) {
        parts.add({
          'inline_data': {
            'mime_type': att.mimeType,
            'data':      att.base64Data,
          }
        });
      }
    }

    if (parts.isEmpty) parts.add({'text': ''});
    return parts;
  }
}