import '../entities/ai_conversation.dart';
import '../entities/ai_message.dart';
import '../entities/ai_stream_event.dart';
import '../entities/attachment.dart';

/// Pure domain contract.
/// Implementations (Gemini, OpenAI, Claude, etc.) live in data/.
abstract interface class AiRepository {
  // ── Messaging ─────────────────────────────────────────────────
  Stream<AiStreamEvent> sendMessage({
    required List<AiMessage> history,
    List<Attachment> attachments,
  });

  /// Stop current streaming generation.
  void stopGeneration();

  // ── Conversation persistence ───────────────────────────────────
  Future<List<AiConversation>> loadConversations();

  Future<void> saveConversation(AiConversation conversation);

  Future<void> deleteConversation(String id);

  Future<void> deleteAllConversations();

  // ── Attachment helpers ─────────────────────────────────────────
  /// Read file bytes and build an [Attachment] domain object.
  Future<Attachment> prepareAttachment(String filePath);

  /// Transcribe a recorded voice file to text.
  Future<String> transcribeVoice(String audioPath);
}
