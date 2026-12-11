import '../entities/ai_conversation.dart';
import '../entities/ai_message.dart';
import '../entities/ai_stream_event.dart';
import '../entities/attachment.dart';
import '../repositories/ai_repository.dart';

// ── Messaging ──────────────────────────────────────────────────

class SendMessageUseCase {
  const SendMessageUseCase(this._repo);
  final AiRepository _repo;

  Stream<AiStreamEvent> execute({
    required List<AiMessage> history,
    List<Attachment> attachments = const [],
  }) =>
      _repo.sendMessage(history: history, attachments: attachments);
}

class StopGenerationUseCase {
  const StopGenerationUseCase(this._repo);
  final AiRepository _repo;

  void execute() => _repo.stopGeneration();
}

// ── Conversations ──────────────────────────────────────────────

class LoadConversationsUseCase {
  const LoadConversationsUseCase(this._repo);
  final AiRepository _repo;

  Future<List<AiConversation>> execute() => _repo.loadConversations();
}

class SaveConversationUseCase {
  const SaveConversationUseCase(this._repo);
  final AiRepository _repo;

  Future<void> execute(AiConversation conversation) =>
      _repo.saveConversation(conversation);
}

class DeleteConversationUseCase {
  const DeleteConversationUseCase(this._repo);
  final AiRepository _repo;

  Future<void> execute(String id) => _repo.deleteConversation(id);
}

class DeleteAllConversationsUseCase {
  const DeleteAllConversationsUseCase(this._repo);
  final AiRepository _repo;

  Future<void> execute() => _repo.deleteAllConversations();
}

// ── Attachments ────────────────────────────────────────────────

class PrepareAttachmentUseCase {
  const PrepareAttachmentUseCase(this._repo);
  final AiRepository _repo;

  Future<Attachment> execute(String filePath) =>
      _repo.prepareAttachment(filePath);
}

class TranscribeVoiceUseCase {
  const TranscribeVoiceUseCase(this._repo);
  final AiRepository _repo;

  Future<String> execute(String audioPath) =>
      _repo.transcribeVoice(audioPath);
}
