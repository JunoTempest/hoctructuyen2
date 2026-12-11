import '../../domain/entities/ai_conversation.dart';
import '../../domain/entities/ai_message.dart';
import '../../domain/entities/ai_stream_event.dart';
import '../../domain/entities/attachment.dart';
import '../../domain/repositories/ai_repository.dart';
import '../datasources/attachment_datasource.dart';
import '../datasources/firebase_datasource.dart';
import '../datasources/gemini_remote_datasource.dart';

/// Concrete repository — wires Gemini + Firebase + Attachment.
class AiRepositoryImpl implements AiRepository {
  AiRepositoryImpl({
    required this.remote,
    required this.firebase,
    required this.attachmentDs,
  });

  final GeminiRemoteDatasource remote;
  final FirebaseAiDatasource   firebase;
  final AttachmentDatasource   attachmentDs;

  // ── Messaging ─────────────────────────────────────────────────

  @override
  Stream<AiStreamEvent> sendMessage({
    required List<AiMessage> history,
    List<Attachment> attachments = const [],
  }) =>
      remote.streamResponse(history);

  @override
  void stopGeneration() => remote.cancel();

  // ── Persistence (Firebase) ────────────────────────────────────

  @override
  Future<List<AiConversation>> loadConversations() =>
      firebase.loadConversations();

  @override
  Future<void> saveConversation(AiConversation conversation) =>
      firebase.saveConversation(conversation);

  @override
  Future<void> deleteConversation(String id) =>
      firebase.deleteConversation(id);

  @override
  Future<void> deleteAllConversations() => firebase.deleteAll();

  // ── Attachments ───────────────────────────────────────────────

  @override
  Future<Attachment> prepareAttachment(String filePath) =>
      attachmentDs.buildFromPath(filePath);

  @override
  Future<String> transcribeVoice(String audioPath) async =>
      '[Voice transcription not yet implemented]';
}