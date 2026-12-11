import '../../domain/entities/ai_conversation.dart';
import '../../domain/entities/ai_message.dart';
import '../../domain/entities/attachment.dart';

/// Immutable UI state.  The View renders exactly this — nothing more.
class AiTutorState {
  const AiTutorState({
    this.conversations      = const [],
    this.currentConversation,
    this.pendingAttachments = const [],
    this.isSending          = false,
    this.isRecording        = false,
    this.errorMessage,
  });

  final List<AiConversation> conversations;
  final AiConversation?       currentConversation;
  final List<Attachment>      pendingAttachments;
  final bool                  isSending;
  final bool                  isRecording;
  final String?               errorMessage;

  // ── Derived ────────────────────────────────────────────────────

  List<AiMessage> get messages =>
      currentConversation?.messages ?? const [];

  bool get hasConversation => currentConversation != null;
  bool get isEmpty         => messages.isEmpty;
  bool get hasPending      => pendingAttachments.isNotEmpty;

  AiTutorState copyWith({
    List<AiConversation>? conversations,
    AiConversation?       currentConversation,
    List<Attachment>?     pendingAttachments,
    bool?                 isSending,
    bool?                 isRecording,
    String?               errorMessage,
    bool                  clearError      = false,
    bool                  clearCurrent    = false,
  }) {
    return AiTutorState(
      conversations:      conversations       ?? this.conversations,
      currentConversation: clearCurrent
          ? null
          : currentConversation ?? this.currentConversation,
      pendingAttachments: pendingAttachments  ?? this.pendingAttachments,
      isSending:          isSending           ?? this.isSending,
      isRecording:        isRecording         ?? this.isRecording,
      errorMessage:       clearError ? null : errorMessage ?? this.errorMessage,
    );
  }
}
