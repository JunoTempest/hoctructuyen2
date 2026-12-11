import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/constants/ai_constants.dart';
import '../../data/datasources/attachment_datasource.dart';
import '../../domain/entities/ai_conversation.dart';
import '../../domain/entities/ai_message.dart';
import '../../domain/entities/ai_stream_event.dart';
import '../../domain/entities/attachment.dart';
import '../../domain/usecases/ai_usecases.dart';
import '../state/ai_tutor_state.dart';

class AiTutorViewModel extends StateNotifier<AiTutorState> {
  AiTutorViewModel({
    required this.sendMessage,
    required this.stopGeneration,
    required this.loadConversations,
    required this.saveConversation,
    required this.deleteConversation,
    required this.deleteAll,
    required this.prepareAttachment,
    required this.transcribeVoice,
    required this.attachmentDs,
  }) : super(const AiTutorState()) {
    // Lắng nghe auth state — Firebase tự restore session khi reload app/web.
    // authStateChanges() fires ngay lập tức với user hiện tại (hoặc null),
    // sau đó fires lại mỗi khi login/logout.
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      debugPrint('[ViewModel] authStateChanges uid=${user?.uid}');
      if (user != null) {
        _loadFromFirebase();
      } else {
        if (mounted) state = const AiTutorState();
      }
    });
  }

  final SendMessageUseCase            sendMessage;
  final StopGenerationUseCase         stopGeneration;
  final LoadConversationsUseCase      loadConversations;
  final SaveConversationUseCase       saveConversation;
  final DeleteConversationUseCase     deleteConversation;
  final DeleteAllConversationsUseCase deleteAll;
  final PrepareAttachmentUseCase      prepareAttachment;
  final TranscribeVoiceUseCase        transcribeVoice;
  final AttachmentDatasource          attachmentDs;

  static const _uuid = Uuid();
  StreamSubscription<User?>? _authSub;

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  // ── Firebase load ──────────────────────────────────────────────

  Future<void> _loadFromFirebase() async {
    try {
      final convs = await loadConversations.execute();
      debugPrint('[ViewModel] loaded ${convs.length} conversations from Firebase');
      if (mounted) state = state.copyWith(conversations: convs);
    } catch (e) {
      debugPrint('[ViewModel] _loadFromFirebase ERROR: $e');
    }
  }

  // ── Conversation management ────────────────────────────────────

  void newConversation() => state = state.copyWith(clearCurrent: true);

  /// Luôn lấy bản mới nhất từ state để đảm bảo messages không bị mất.
  void openConversation(AiConversation conv) {
    final fresh = state.conversations.firstWhere(
          (c) => c.id == conv.id,
      orElse: () => conv,
    );
    state = state.copyWith(currentConversation: fresh);
  }

  Future<void> removeConversation(String id) async {
    try { await deleteConversation.execute(id); } catch (_) {}
    if (!mounted) return;
    state = state.copyWith(
      conversations: state.conversations.where((c) => c.id != id).toList(),
      clearCurrent:  state.currentConversation?.id == id,
    );
  }

  Future<void> removeAllConversations() async {
    try { await deleteAll.execute(); } catch (_) {}
    if (!mounted) return;
    state = state.copyWith(conversations: [], clearCurrent: true);
  }

  // ── Sending messages ───────────────────────────────────────────

  Future<void> send(String text) async {
    final trimmed     = text.trim();
    final attachments = List<Attachment>.from(state.pendingAttachments);
    if (trimmed.isEmpty && attachments.isEmpty) return;
    if (state.isSending) return;

    state = state.copyWith(pendingAttachments: []);

    AiConversation conv = state.currentConversation ?? _createNewConv(trimmed);
    final isNew = state.currentConversation == null;

    if (isNew) {
      state = state.copyWith(
        currentConversation: conv,
        conversations: [conv, ...state.conversations],
      );
    }

    final userMsg = AiMessage(
      role: 'user', content: trimmed,
      createdAt: DateTime.now(), attachments: attachments,
    );
    final aiPlaceholder = AiMessage(
      role: 'assistant', content: '',
      createdAt: DateTime.now(), isLoading: true,
    );

    conv = conv.copyWith(messages: [...conv.messages, userMsg, aiPlaceholder]);
    _updateCurrent(conv);
    state = state.copyWith(isSending: true, clearError: true);

    final buffer = StringBuffer();
    final aiIdx  = conv.messages.length - 1;

    await for (final event in sendMessage.execute(
      history:     conv.messages.where((m) => !m.isLoading).toList(),
      attachments: attachments,
    )) {
      if (!mounted) return;

      switch (event) {
        case AiStarted():
        case AiThinking():
          break;

        case AiChunk():
          buffer.write(event.text);
          final current = state.currentConversation;
          if (current == null) break;
          final msgs = List<AiMessage>.from(current.messages);
          if (aiIdx < msgs.length) {
            msgs[aiIdx] = aiPlaceholder.copyWith(
              content: buffer.toString(), isLoading: false,
            );
            _updateCurrent(current.copyWith(messages: msgs));
          }

        case AiCompleted():
          state = state.copyWith(isSending: false);
          await _persistCurrent();

        case AiError():
          final current = state.currentConversation;
          if (current != null) {
            final msgs = List<AiMessage>.from(current.messages);
            if (aiIdx < msgs.length) {
              msgs[aiIdx] = aiPlaceholder.copyWith(
                content: '❌ ${event.message}', isLoading: false,
              );
              _updateCurrent(current.copyWith(messages: msgs));
            }
          }
          state = state.copyWith(
            isSending: false, errorMessage: event.message,
          );
      }
    }

    if (mounted && state.isSending) state = state.copyWith(isSending: false);
  }

  void stop() {
    stopGeneration.execute();
    state = state.copyWith(isSending: false);
  }

  Future<void> retry() async {
    final msgs = state.messages;
    if (msgs.isEmpty) return;
    final withoutLast = msgs.sublist(0, msgs.length - 1);
    _updateCurrent(state.currentConversation!.copyWith(messages: withoutLast));
    final lastUser = withoutLast.lastWhere(
          (m) => m.isUser, orElse: () => withoutLast.last,
    );
    await send(lastUser.content);
  }

  // ── Attachments ────────────────────────────────────────────────

  Future<void> addImageFromGallery() async {
    final att = await attachmentDs.pickImageFromGallery();
    if (att != null) _addPending(att);
  }

  Future<void> addImageFromCamera() async {
    final att = await attachmentDs.pickImageFromCamera();
    if (att != null) _addPending(att);
  }

  Future<void> addFiles() async {
    for (final a in await attachmentDs.pickFiles()) _addPending(a);
  }

  Future<void> addVoice(String audioPath, int durationSec) async {
    _addPending(await attachmentDs.buildVoiceAttachment(audioPath, durationSec));
  }

  void removePending(String id) {
    state = state.copyWith(
      pendingAttachments: state.pendingAttachments.where((a) => a.id != id).toList(),
    );
  }

  void _addPending(Attachment att) {
    state = state.copyWith(
      pendingAttachments: [...state.pendingAttachments, att],
    );
  }

  // ── Private helpers ────────────────────────────────────────────

  AiConversation _createNewConv(String firstMsg) {
    final title = firstMsg.length > AiConstants.maxConversationTitleLength
        ? '${firstMsg.substring(0, AiConstants.maxConversationTitleLength)}...'
        : firstMsg;
    return AiConversation(
      id: _uuid.v4(), title: title,
      createdAt: DateTime.now(), messages: [],
    );
  }

  /// Sync currentConversation vào conversations list cùng lúc.
  /// Đảm bảo openConversation() luôn có đủ messages.
  void _updateCurrent(AiConversation updated) {
    state = state.copyWith(
      currentConversation: updated,
      conversations: state.conversations
          .map((c) => c.id == updated.id ? updated : c)
          .toList(),
    );
  }

  /// Save lên Firebase. State không bao giờ bị overwrite từ remote.
  Future<void> _persistCurrent() async {
    final conv = state.currentConversation;
    if (conv == null) return;
    try {
      await saveConversation.execute(conv);
      debugPrint('[ViewModel] persisted conv ${conv.id}');
    } catch (e) {
      debugPrint('[ViewModel] _persistCurrent ERROR: $e');
    }
  }
}