// lib/features/ai_tutor/presentation/views/ai_tutor_screen.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../../../../core/constants/app_constants.dart';

class AiMessage {
  const AiMessage({required this.role, required this.content, this.isLoading = false});
  final String role;
  final String content;
  final bool isLoading;
}

class AiTutorScreen extends StatefulWidget {
  const AiTutorScreen({super.key});
  @override
  State<AiTutorScreen> createState() => _AiTutorScreenState();
}

class _AiTutorScreenState extends State<AiTutorScreen> {
  final _ctrl       = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _messages   = <AiMessage>[];
  bool _sending = false;

  static const _system =
      'Bạn là AI trợ giảng thông minh, hỗ trợ học sinh Việt Nam từ lớp 1 đến lớp 12. '
      'Giải thích bài tập rõ ràng, từng bước, dễ hiểu bằng tiếng Việt. '
      'Với toán học hãy trình bày từng bước tính toán. '
      'Luôn khuyến khích học sinh tự suy nghĩ trước khi đưa đáp án. '
      'Với tiếng anh thì hãy trả lời tiếng anh và những gợi ý tiếng việt.';

  @override
  void dispose() { _ctrl.dispose(); _scrollCtrl.dispose(); super.dispose(); }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(_scrollCtrl.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _sending) return;
    _ctrl.clear();
    setState(() {
      _messages.add(AiMessage(role: 'user', content: text));
      _messages.add(const AiMessage(role: 'assistant', content: '', isLoading: true));
      _sending = true;
    });
    _scrollToBottom();
    try {
      final history = _messages
          .where((m) => !m.isLoading)
          .map((m) => {'role': m.role == 'user' ? 'user' : 'model', 'parts': [{'text': m.content}]})
          .toList();
      final res = await http.post(
        Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash-lite:generateContent?key=${AppConstants.geminiApiKey}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'system_instruction': {'parts': [{'text': _system}]}, 'contents': history}),
      ).timeout(const Duration(seconds: 30));
      final answer = res.statusCode == 200
          ? ((jsonDecode(utf8.decode(res.bodyBytes))['candidates'] as List?)?.first['content']['parts'][0]['text'] as String? ?? 'Không có phản hồi')
          : '❌ Lỗi server: ${res.statusCode}';
      setState(() => _messages[_messages.length - 1] = AiMessage(role: 'assistant', content: answer));
    } on TimeoutException {
      setState(() => _messages[_messages.length - 1] = const AiMessage(role: 'assistant', content: '❌ Hết thời gian chờ, thử lại nhé.'));
    } catch (e) {
      setState(() => _messages[_messages.length - 1] = AiMessage(role: 'assistant', content: '❌ Có lỗi: $e'));
    } finally {
      if (mounted) setState(() => _sending = false);
      _scrollToBottom();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFF0a0f1e),
    appBar: AppBar(
      backgroundColor: const Color(0xFF080e1d),
      title: Row(children: [
        Container(
          width: 32, height: 32,
          decoration: BoxDecoration(color: const Color(0xFF6366f1).withValues(alpha: 0.2), borderRadius: BorderRadius.circular(8)),
          child: const Icon(Icons.auto_awesome, color: Color(0xFF818cf8), size: 18),
        ),
        const SizedBox(width: 10),
        const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('AI Trợ giảng', style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
          Text('Hỏi bất kỳ bài tập nào', style: TextStyle(color: Colors.white38, fontSize: 10)),
        ]),
      ]),
      actions: [
        if (_messages.isNotEmpty)
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white54, size: 20),
            onPressed: () => setState(() => _messages.clear()),
          ),
      ],
    ),
    body: Column(children: [
      Expanded(
        child: _messages.isEmpty
            ? const _EmptyState()
            : ListView.builder(
          controller: _scrollCtrl,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          itemCount: _messages.length,
          itemBuilder: (_, i) => _MessageBubble(msg: _messages[i]),
        ),
      ),
      _InputBar(controller: _ctrl, sending: _sending, onSend: _send),
    ]),
  );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
      Container(width: 72, height: 72,
          decoration: BoxDecoration(color: const Color(0xFF6366f1).withValues(alpha: 0.15), shape: BoxShape.circle),
          child: const Icon(Icons.auto_awesome, color: Color(0xFF818cf8), size: 36)),
      const SizedBox(height: 16),
      const Text('AI Trợ giảng', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      const Text('Hỏi bất kỳ bài tập nào,\nAI sẽ giải thích từng bước cho bạn!',
          textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 13, height: 1.5)),
      const SizedBox(height: 24),
      Wrap(spacing: 8, runSpacing: 8, children: ['📐 Giải phương trình', '📖 Phân tích bài thơ', '🧪 Bài tập hóa học', '🗺️ Địa lý Việt Nam', '💻 Tin học', '🔬 Vật lý']
          .map((s) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: const Color(0xFF1e293b), borderRadius: BorderRadius.circular(20), border: Border.all(color: const Color(0xFF334155))),
        child: Text(s, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      )).toList()),
    ])),
  );
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.msg});
  final AiMessage msg;
  @override
  Widget build(BuildContext context) {
    final isUser = msg.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.82),
        margin: const EdgeInsets.only(bottom: 12),
        child: Column(crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
          Row(mainAxisSize: MainAxisSize.min, children: isUser
              ? [const Text('Bạn', style: TextStyle(color: Colors.white38, fontSize: 11)), const SizedBox(width: 6),
            const CircleAvatar(radius: 10, backgroundColor: Color(0xFF3b82f6), child: Icon(Icons.person, size: 12, color: Colors.white))]
              : [const CircleAvatar(radius: 10, backgroundColor: Color(0xFF6366f1), child: Icon(Icons.auto_awesome, size: 12, color: Colors.white)),
            const SizedBox(width: 6), const Text('AI Trợ giảng', style: TextStyle(color: Colors.white38, fontSize: 11))]),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isUser ? const Color(0xFF1d4ed8) : const Color(0xFF1e293b),
              borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16), topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isUser ? 16 : 4), bottomRight: Radius.circular(isUser ? 4 : 16)),
              border: isUser ? null : Border.all(color: const Color(0xFF334155)),
            ),
            child: msg.isLoading ? const _TypingIndicator()
                : SelectableText(msg.content,
                style: TextStyle(color: isUser ? Colors.white : Colors.white.withValues(alpha: 0.9), fontSize: 14, height: 1.5)),
          ),
        ]),
      ),
    );
  }
}

class _TypingIndicator extends StatefulWidget {
  const _TypingIndicator();
  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}
class _TypingIndicatorState extends State<_TypingIndicator> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  @override
  void initState() { super.initState(); _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true); }
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: List.generate(3, (i) => AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) => Container(
        width: 8, height: 8, margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
            color: const Color(0xFF818cf8).withValues(alpha: 0.3 + 0.7 * ((_ctrl.value + i * 0.33) % 1.0)),
            shape: BoxShape.circle),
      ),
    )),
  );
}

class _InputBar extends StatelessWidget {
  const _InputBar({required this.controller, required this.sending, required this.onSend});
  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;
  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.only(left: 12, right: 8, top: 8, bottom: MediaQuery.of(context).viewInsets.bottom + 12),
    decoration: const BoxDecoration(color: Color(0xFF0f172a), border: Border(top: BorderSide(color: Color(0xFF1e293b)))),
    child: Row(children: [
      Expanded(child: Container(
        decoration: BoxDecoration(color: const Color(0xFF1e293b), borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xFF334155))),
        child: TextField(
          controller: controller, onSubmitted: (_) => onSend(),
          textInputAction: TextInputAction.send, maxLines: 4, minLines: 1,
          style: const TextStyle(color: Colors.white, fontSize: 14),
          decoration: const InputDecoration(
            hintText: 'Hỏi bài tập, giải thích khái niệm...',
            hintStyle: TextStyle(color: Colors.white38, fontSize: 13),
            border: OutlineInputBorder(borderSide: BorderSide.none),
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
        ),
      )),
      const SizedBox(width: 8),
      GestureDetector(
        onTap: sending ? null : onSend,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 44, height: 44,
          decoration: BoxDecoration(color: sending ? const Color(0xFF334155) : const Color(0xFF6366f1), shape: BoxShape.circle),
          child: sending
              ? const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
        ),
      ),
    ]),
  );
}