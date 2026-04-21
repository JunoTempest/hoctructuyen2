// lib/features/sessions/domain/entities/session_document_entity.dart

class SessionDocumentEntity {
  final String id;
  final String url;
  final String title;
  final String type; // link | pdf | image | other
  final String? addedBy;
  final String? addedByName;
  final DateTime? addedAt;

  const SessionDocumentEntity({
    required this.id,
    required this.url,
    required this.title,
    required this.type,
    this.addedBy,
    this.addedByName,
    this.addedAt,
  });

  String get emoji => switch (type) {
        'pdf' => '📄',
        'image' => '🖼️',
        _ => '🔗',
      };
}
