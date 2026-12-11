import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_theme.dart';
import '../providers/ai_tutor_providers.dart';
import '../state/ai_tutor_state.dart';
import '../viewmodels/ai_tutor_viewmodel.dart';
import '../widgets/ai_header.dart';
import '../widgets/empty_state.dart';
import '../widgets/history_drawer.dart';
import '../widgets/input_bar.dart';
import '../widgets/message_bubble.dart';

class AiTutorScreen extends ConsumerStatefulWidget {
  const AiTutorScreen({super.key});

  @override
  ConsumerState<AiTutorScreen> createState() => _AiTutorScreenState();
}

class _AiTutorScreenState extends ConsumerState<AiTutorScreen> {
  final _inputCtrl   = TextEditingController();
  final _scrollCtrl  = ScrollController();
  bool  _showDrawer  = false;

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent,
          duration: const Duration(milliseconds: 150),
          curve:    Curves.easeOut,
        );
      }
    });
  }

  // ── Intent helpers (view → viewmodel) ─────────────────────────

  AiTutorViewModel get _vm =>
      ref.read(aiTutorViewModelProvider.notifier);

  Future<void> _send() async {
    final text = _inputCtrl.text;
    _inputCtrl.clear();
    await _vm.send(text);
    _scrollToBottom();
  }

  // ── Build ──────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final state  = ref.watch(aiTutorViewModelProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Color tokens — sourced from AppTheme, same as other screens
    final scaffoldBg = isDark ? AppColors.darkBg      : AppColors.bg;
    final headerBg   = isDark ? AppColors.darkSurface  : Colors.white;
    final inputBg    = isDark ? AppColors.darkSurface  : Colors.white;
    final border     = isDark ? AppColors.darkBorder   : AppColors.border;
    final textMain   =
        isDark ? const Color(0xFFEEEEEE) : AppColors.textPrimary;
    final textSub    =
        isDark ? const Color(0xFF6B7280) : AppColors.textSub;

    // Auto-scroll when new messages arrive
    if (state.isSending) _scrollToBottom();

    return Scaffold(
      backgroundColor: scaffoldBg,
      body: Stack(
        children: [
          // ── Main column ───────────────────────────────────────
          SafeArea(
            child: Column(children: [
              AiHeader(
                headerBg:  headerBg,
                border:    border,
                textMain:  textMain,
                textSub:   textSub,
                title:     state.currentConversation?.title ?? 'AI Trợ giảng',
                onMenu:    () => setState(() => _showDrawer = !_showDrawer),
                onNewChat: state.hasConversation
                    ? () => _vm.newConversation()
                    : null,
              ),

              // ── Messages ────────────────────────────────────
              Expanded(child: _buildMessageList(state, isDark, border, textMain, textSub)),

              // ── Error snack (auto-dismiss) ──────────────────
              if (state.errorMessage != null)
                _ErrorBanner(message: state.errorMessage!, textSub: textSub),

              // ── Input bar ───────────────────────────────────
              InputBar(
                controller:         _inputCtrl,
                isSending:          state.isSending,
                inputBg:            inputBg,
                border:             border,
                textMain:           textMain,
                textSub:            textSub,
                pendingAttachments: state.pendingAttachments,
                onSend:             _send,
                onStop:             _vm.stop,
                onPickImage:        _vm.addImageFromGallery,
                onPickCamera:       _vm.addImageFromCamera,
                onPickFile:         _vm.addFiles,
                onPickVoice:        () {/* TODO: open recorder sheet */},
                onRemoveAttachment: _vm.removePending,
              ),
            ]),
          ),

          // ── History drawer overlay ────────────────────────────
          if (_showDrawer) ...[
            GestureDetector(
              onTap: () => setState(() => _showDrawer = false),
              child: Container(color: Colors.black54),
            ),
            Positioned(
              left: 0, top: 0, bottom: 0,
              width: MediaQuery.of(context).size.width * 0.82,
              child: HistoryDrawer(
                conversations: state.conversations,
                current:       state.currentConversation,
                border:        border,
                onNew: () {
                  _vm.newConversation();
                  setState(() => _showDrawer = false);
                },
                onOpen: (conv) {
                  _vm.openConversation(conv);
                  setState(() => _showDrawer = false);
                  _scrollToBottom();
                },
                onDelete:    (id) => _vm.removeConversation(id),
                onDeleteAll: _vm.removeAllConversations,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMessageList(
    AiTutorState state,
    bool isDark,
    Color border,
    Color textMain,
    Color textSub,
  ) {
    if (state.isEmpty && !state.isSending) {
      return AiEmptyState(
        isDark:   isDark,
        textMain: textMain,
        textSub:  textSub,
        border:   border,
        onPrompt: (p) async {
          _inputCtrl.text = p;
          await _send();
        },
      );
    }

    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      itemCount:   state.messages.length,
      itemBuilder: (_, i) {
        final msg = state.messages[i];
        return MessageBubble(
          msg:      msg,
          isDark:   isDark,
          border:   border,
          textMain: textMain,
          textSub:  textSub,
          onRetry:  msg.isAssistant && !msg.isLoading
              ? _vm.retry
              : null,
        );
      },
    );
  }
}

// ── Error banner ──────────────────────────────────────────────────

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.textSub});
  final String message;
  final Color  textSub;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: Colors.red.withValues(alpha: 0.12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(
          '⚠️ $message',
          style: TextStyle(color: textSub, fontSize: 12),
        ),
      );
}
