import 'package:flutter/foundation.dart';
import 'ai_message.dart';

@immutable
class AiConversation {
  const AiConversation({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.messages,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final List<AiMessage> messages;

  bool get isEmpty    => messages.isEmpty;
  bool get isNotEmpty => messages.isNotEmpty;

  String get preview {
    if (messages.isEmpty) return '';
    final last = messages.lastWhere(
      (e) => !e.isLoading,
      orElse: () => messages.last,
    );
    final text = last.content
        .replaceAll(RegExp(r'\*+|#{1,6}\s|`+|\$+'), '')
        .trim();
    return text.length > 60 ? '${text.substring(0, 60)}...' : text;
  }

  String get timeLabel {
    final now  = DateTime.now();
    final diff = now.difference(createdAt);
    if (diff.inMinutes < 1)  return 'Vừa xong';
    if (diff.inHours   < 1)  return '${diff.inMinutes} phút trước';
    if (diff.inDays    < 1)  return '${diff.inHours} giờ trước';
    if (diff.inDays    < 7)  return '${diff.inDays} ngày trước';
    return '${createdAt.day}/${createdAt.month}/${createdAt.year}';
  }

  AiConversation copyWith({
    String? id,
    String? title,
    DateTime? createdAt,
    List<AiMessage>? messages,
  }) {
    return AiConversation(
      id:        id        ?? this.id,
      title:     title     ?? this.title,
      createdAt: createdAt ?? this.createdAt,
      messages:  messages  ?? this.messages,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AiConversation &&
          id        == other.id &&
          title     == other.title &&
          createdAt == other.createdAt &&
          listEquals(messages, other.messages);

  @override
  int get hashCode =>
      Object.hash(id, title, createdAt, Object.hashAll(messages));
}
