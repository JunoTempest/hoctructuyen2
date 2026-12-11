import 'package:flutter/foundation.dart';
import 'attachment.dart';

@immutable
class AiMessage {
  const AiMessage({
    required this.role,
    required this.content,
    required this.createdAt,
    this.attachments = const [],
    this.isLoading = false,
  });

  final String role;
  final String content;
  final DateTime createdAt;
  final List<Attachment> attachments;
  final bool isLoading;

  bool get isUser => role == 'user';
  bool get isAssistant => role == 'assistant';
  bool get hasAttachments => attachments.isNotEmpty;

  AiMessage copyWith({
    String? role,
    String? content,
    DateTime? createdAt,
    List<Attachment>? attachments,
    bool? isLoading,
  }) {
    return AiMessage(
      role: role ?? this.role,
      content: content ?? this.content,
      createdAt: createdAt ?? this.createdAt,
      attachments: attachments ?? this.attachments,
      isLoading: isLoading ?? this.isLoading,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiMessage &&
          role == other.role &&
          content == other.content &&
          createdAt == other.createdAt &&
          listEquals(attachments, other.attachments) &&
          isLoading == other.isLoading;

  @override
  int get hashCode =>
      Object.hash(role, content, createdAt, Object.hashAll(attachments), isLoading);
}
