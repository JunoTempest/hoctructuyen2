import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateNotifierProvider;

import '../../data/datasources/attachment_datasource.dart';
import '../../data/datasources/firebase_datasource.dart';
import '../../data/datasources/gemini_remote_datasource.dart';
import '../../data/repositories/ai_repository_impl.dart';
import '../../domain/repositories/ai_repository.dart';
import '../../domain/usecases/ai_usecases.dart';
import '../state/ai_tutor_state.dart';
import '../viewmodels/ai_tutor_viewmodel.dart';

// ── Datasources ────────────────────────────────────────────────

final geminiRemoteProvider = Provider<GeminiRemoteDatasource>((ref) {
  return GeminiRemoteDatasource();
});

final firebaseAiProvider = Provider<FirebaseAiDatasource>((_) {
  return FirebaseAiDatasource();
});

final attachmentDsProvider = Provider<AttachmentDatasource>((_) {
  return const AttachmentDatasource();
});

// ── Repository ────────────────────────────────────────────────

final aiRepositoryProvider = Provider<AiRepository>((ref) {
  return AiRepositoryImpl(
    remote:       ref.read(geminiRemoteProvider),
    firebase:     ref.read(firebaseAiProvider),
    attachmentDs: ref.read(attachmentDsProvider),
  );
});

// ── Use-cases ─────────────────────────────────────────────────

final sendMessageUseCaseProvider = Provider((ref) =>
    SendMessageUseCase(ref.read(aiRepositoryProvider)));

final stopGenerationUseCaseProvider = Provider((ref) =>
    StopGenerationUseCase(ref.read(aiRepositoryProvider)));

final loadConversationsUseCaseProvider = Provider((ref) =>
    LoadConversationsUseCase(ref.read(aiRepositoryProvider)));

final saveConversationUseCaseProvider = Provider((ref) =>
    SaveConversationUseCase(ref.read(aiRepositoryProvider)));

final deleteConversationUseCaseProvider = Provider((ref) =>
    DeleteConversationUseCase(ref.read(aiRepositoryProvider)));

final deleteAllConversationsUseCaseProvider = Provider((ref) =>
    DeleteAllConversationsUseCase(ref.read(aiRepositoryProvider)));

final prepareAttachmentUseCaseProvider = Provider((ref) =>
    PrepareAttachmentUseCase(ref.read(aiRepositoryProvider)));

final transcribeVoiceUseCaseProvider = Provider((ref) =>
    TranscribeVoiceUseCase(ref.read(aiRepositoryProvider)));

// ── ViewModel (StateNotifier) ─────────────────────────────────

final aiTutorViewModelProvider =
StateNotifierProvider<AiTutorViewModel, AiTutorState>((ref) {
  return AiTutorViewModel(
    sendMessage:       ref.read(sendMessageUseCaseProvider),
    stopGeneration:    ref.read(stopGenerationUseCaseProvider),
    loadConversations: ref.read(loadConversationsUseCaseProvider),
    saveConversation:  ref.read(saveConversationUseCaseProvider),
    deleteConversation: ref.read(deleteConversationUseCaseProvider),
    deleteAll:         ref.read(deleteAllConversationsUseCaseProvider),
    prepareAttachment: ref.read(prepareAttachmentUseCaseProvider),
    transcribeVoice:   ref.read(transcribeVoiceUseCaseProvider),
    attachmentDs:      ref.read(attachmentDsProvider),
  );
});