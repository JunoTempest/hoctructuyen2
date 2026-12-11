import '../../domain/entities/ai_conversation.dart';
import '../../domain/entities/ai_message.dart';
import 'ai_message_model.dart';

/// Stateless JSON ↔ domain converter. Does NOT extend AiConversation.
class AiConversationModel {
  const AiConversationModel._();

  static AiConversation fromJson(Map<String, dynamic> json) => AiConversation(
    id:        json['id'] as String,
    title:     json['title'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    messages:  (json['messages'] as List)
        .map((e) => AiMessageModel.fromJson(e as Map<String, dynamic>))
        .toList(),
  );

  static Map<String, dynamic> toJson(AiConversation c) => {
    'id':        c.id,
    'title':     c.title,
    'createdAt': c.createdAt.toIso8601String(),
    'messages':  c.messages
        .where((m) => !m.isLoading)
        .map(AiMessageModel.toJson)
        .toList(),
  };
}