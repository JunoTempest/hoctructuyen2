// lib/features/classroom/presentation/views/classroom_screen.dart
import 'dart:async';
import 'dart:convert';

import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/classroom_provider.dart';
import '../../../../core/di/firebase_providers.dart';
import '../providers/whiteboard_provider.dart';
import '../../domain/entities/whiteboard_stroke_entity.dart';
import '../widgets/toolbar_widget.dart';
import '../widgets/video_tile.dart';
import '../widgets/whiteboard_canvas.dart';
import '../widgets/doc_panel.dart';

class _ChatMsg {
  const _ChatMsg({required this.sender, required this.text,
    required this.isAI, required this.time, this.isMe = false});
  final String sender, text;
  final bool isAI, isMe;
  final DateTime time;
}

class ClassroomScreen extends ConsumerStatefulWidget {
  const ClassroomScreen({
    super.key,
    required this.sessionId,
    required this.channelName,
    required this.sessionTitle,
    this.startTime,
    this.isTeacher = false,
  });
  final String sessionId, channelName, sessionTitle;
  final DateTime? startTime;
  final bool isTeacher;
  @override
  ConsumerState<ClassroomScreen> createState() => _ClassroomScreenState();
}

class _ClassroomScreenState extends ConsumerState<ClassroomScreen>
    with TickerProviderStateMixin {
  final _chatCtrl   = TextEditingController();
  final _chatScroll = ScrollController();
  final _msgs       = <_ChatMsg>[];
  bool  _chatOpen   = false;
  bool  _aiLoading  = false;
  int   _unread     = 0;
  Timer?    _timer;
  Duration  _elapsed = Duration.zero;
  late TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this); // board, docs, chat
    _tabCtrl.addListener(_onTabChanged);
    // Cho phép xoay ngang trong lớp học
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    WidgetsBinding.instance.addPostFrameCallback((_) => _joinRoom());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _elapsed = DateTime.now()
          .difference(widget.startTime ?? DateTime.now()));
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _tabCtrl.removeListener(_onTabChanged);
    _chatCtrl.dispose(); _chatScroll.dispose(); _tabCtrl.dispose();
    // Trả về portrait-only khi ra khỏi lớp học
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    super.dispose();
  }

  void _onTabChanged() {
    final user = ref.read(authStateStreamProvider).value;
    if (user == null || !user.isTeacher) return;
    if (!_tabCtrl.indexIsChanging) return;
    ref.read(classroomSessionProvider.notifier).syncTeacherView(
      ref.read(firebaseFirestoreProvider),
      widget.sessionId,
      tab: _tabCtrl.index,
    );
  }

  Future<void> _joinRoom() async {
    final user = ref.read(authStateStreamProvider).value;
    if (user == null) return;
    debugPrint('[Classroom] joinRoom user=${user.id} isTeacher=${user.isTeacher}');
    await ref.read(classroomViewModelProvider.notifier).joinRoom(
      channelName: widget.channelName,
      sessionId:   widget.sessionId,
      isTeacher:   user.isTeacher,
    );
  }

  Future<void> _leaveRoom() async {
    final user = ref.read(authStateStreamProvider).value;
    final isTeacher = user?.isTeacher ?? widget.isTeacher;

    // 0 = ở lại, 1 = rời phòng, 2 = kết thúc lớp học
    final choice = await showDialog<int>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1e293b),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Rời phòng?', style: TextStyle(color: Colors.white, fontSize: 15)),
        content: Text(
          isTeacher
              ? 'Chọn "Rời phòng" để tạm rời (học sinh vẫn chờ).\nChọn "Kết thúc lớp" để đóng buổi học.'
              : 'Bạn muốn rời phòng học?',
          style: const TextStyle(color: Colors.white60, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 0),
            child: const Text('Ở lại', style: TextStyle(color: Color(0xFF94a3b8))),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 1),
            child: const Text('Rời phòng', style: TextStyle(color: Colors.orangeAccent)),
          ),
          if (isTeacher)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.pop(context, 2),
              child: const Text('Kết thúc lớp'),
            )
          else
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.pop(context, 1),
              child: const Text('Rời phòng'),
            ),
        ],
      ),
    );

    if (choice == null || choice == 0 || !mounted) return;

    // choice=1 → rời tạm (ongoing), choice=2 → kết thúc hẳn (completed)
    final endSession = choice == 2;
    await ref.read(classroomViewModelProvider.notifier)
        .leaveRoom(widget.sessionId, endSession: endSession);
    if (mounted) context.canPop() ? context.pop() : context.go('/dashboard');
  }

  void _sendChat() {
    final text = _chatCtrl.text.trim();
    if (text.isEmpty) return;
    final user = ref.read(authStateStreamProvider).value;
    final isAI = text.startsWith('@trợ giảng') || text.startsWith('@tro giang');
    _chatCtrl.clear();
    // Write to Firestore for real-time sync
    FirebaseFirestore.instance
        .collection('sessions')
        .doc(widget.sessionId)
        .collection('messages')
        .add({
      'sender': user?.displayName ?? 'Bạn',
      'senderId': user?.id ?? '',
      'text': text,
      'isAI': false,
      'time': FieldValue.serverTimestamp(),
    }).ignore();
    if (isAI) _callGemini(text.replaceAll(RegExp(r'@trợ giảng|@tro giang'), '').trim());
  }

  Future<void> _callGemini(String q) async {
    setState(() => _aiLoading = true);
    try {
      final res = await http.post(
        Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/gemini-1.5-flash:generateContent?key=${AppConstants.geminiApiKey}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'contents': [{'parts': [{'text': 'Bạn là trợ giảng AI. Hướng dẫn từng bước, KHÔNG đưa đáp án thẳng. Câu hỏi: $q'}]}]}),
      );
      if (res.statusCode == 200 && mounted) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        final answer = (j['candidates'] as List?)?.first['content']['parts'][0]['text'] as String? ?? 'Không có phản hồi';
        // Write AI response to Firestore
        FirebaseFirestore.instance
            .collection('sessions')
            .doc(widget.sessionId)
            .collection('messages')
            .add({
          'sender': '🤖 Trợ giảng AI',
          'senderId': 'ai',
          'text': answer,
          'isAI': true,
          'time': FieldValue.serverTimestamp(),
        }).ignore();
      }
    } catch (e) { debugPrint('[Gemini] $e'); }
    finally { if (mounted) setState(() => _aiLoading = false); }
  }

  void _scrollChat() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_chatScroll.hasClients) _chatScroll.animateTo(
        _chatScroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
  });

  String get _elapsedStr {
    final h = _elapsed.inHours;
    final m = (_elapsed.inMinutes % 60).toString().padLeft(2, '0');
    final s = (_elapsed.inSeconds % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final user      = ref.watch(authStateStreamProvider).value;
    final agora     = ref.watch(classroomViewModelProvider);
    final session   = ref.watch(classroomSessionProvider);
    final strokes   = ref.watch(boardStrokesProvider(widget.sessionId));
    final isSyncing = ref.watch(whiteboardViewModelProvider).isSyncing;
    final isTeacher = user?.isTeacher ?? widget.isTeacher;
    final canDraw   = isTeacher || session.studentCanDraw;
    // FIX: engine chỉ có khi AgoraConnected
    final engine    = agora is AgoraConnected
        ? ref.read(classroomViewModelProvider.notifier).engine : null;
    final connected = agora is AgoraConnected ? agora : null;
    final isLandscape = MediaQuery.of(context).orientation == Orientation.landscape;

    ref.listen<AgoraState>(classroomViewModelProvider, (_, next) {
      if (next is AgoraEnded && mounted) context.canPop() ? context.pop() : context.go('/dashboard');
    });

    // Student follows teacher tab (trừ chat)
    if (!(user?.isTeacher ?? false)) {
      final syncTab = ref.watch(classroomSessionProvider).syncTab;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _tabCtrl.index != syncTab && syncTab != 2) {
          _tabCtrl.animateTo(syncTab);
        }
      });
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (dp, _) { if (!dp) _leaveRoom(); },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        backgroundColor: const Color(0xFF0a0f1e),
        body: SafeArea(child: Column(children: [
          _TopBar(title: widget.sessionTitle, elapsed: _elapsedStr,
              connected: connected, channelName: widget.channelName,
              chatOpen: _chatOpen, unread: _unread, isLandscape: isLandscape,
              onChatToggle: () => setState(() { _chatOpen = !_chatOpen; _unread = 0; })),
          Expanded(child: isLandscape
              ? _Landscape(user: user, agora: agora, session: session,
              connected: connected, engine: engine, strokes: strokes,
              canDraw: canDraw, isTeacher: isTeacher, isSyncing: isSyncing,
              chatOpen: _chatOpen, myId: user?.id ?? '', aiLoading: _aiLoading,
              chatScroll: _chatScroll, chatCtrl: _chatCtrl,
              tabCtrl: _tabCtrl,
              onSend: _sendChat, onRemoteTap: isTeacher ? _showRemoteControls : null,
              sessionId: widget.sessionId, channelName: widget.channelName,
              onRetry: _joinRoom,
              onToggleDraw: isTeacher ? () {
                final cur = ref.read(classroomSessionProvider).studentCanDraw;
                ref.read(classroomSessionProvider.notifier).syncStudentCanDraw(
                    ref.read(firebaseFirestoreProvider), widget.sessionId, !cur);
              } : null)
              : _Portrait(user: user, agora: agora, session: session,
              connected: connected, engine: engine, strokes: strokes,
              canDraw: canDraw, isTeacher: isTeacher, isSyncing: isSyncing,
              tabCtrl: _tabCtrl, myId: user?.id ?? '', aiLoading: _aiLoading,
              chatScroll: _chatScroll, chatCtrl: _chatCtrl, unread: _unread,
              onSend: _sendChat, onRemoteTap: isTeacher ? _showRemoteControls : null,
              sessionId: widget.sessionId, channelName: widget.channelName,
              onRetry: _joinRoom,
              onToggleDraw: isTeacher ? () {
                final cur = ref.read(classroomSessionProvider).studentCanDraw;
                ref.read(classroomSessionProvider.notifier).syncStudentCanDraw(
                    ref.read(firebaseFirestoreProvider), widget.sessionId, !cur);
              } : null)),
          // toolbar đã chuyển vào trong _Portrait/_Landscape
          _BottomBar(agora: agora, session: session, isTeacher: isTeacher,
              connected: connected, onLeave: _leaveRoom,
              onToggleAudio: () => ref.read(classroomViewModelProvider.notifier).toggleAudio(),
              onToggleVideo: () => ref.read(classroomViewModelProvider.notifier).toggleVideo(),
              onScreenShare: () => session.isScreenSharing
                  ? ref.read(classroomViewModelProvider.notifier).stopScreenShare()
                  : ref.read(classroomViewModelProvider.notifier).startScreenShare(),
              onDoc: () => _showDocSheet()),
        ])),
      ),
    );
  }

  void _showRemoteControls(int uid) {
    final vm = ref.read(classroomViewModelProvider.notifier);
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1e293b),
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 36, height: 4, margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(color: Colors.white24,
                  borderRadius: BorderRadius.circular(2))),
          Text('Điều khiển (uid $uid)', style: const TextStyle(
              color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          Wrap(spacing: 16, runSpacing: 12, alignment: WrapAlignment.center, children: [
            _RBtn(Icons.mic_off_outlined, 'Tắt mic', () { Navigator.pop(context); vm.muteRemoteAudio(uid, true); }),
            _RBtn(Icons.mic_outlined, 'Bật mic', () { Navigator.pop(context); vm.muteRemoteAudio(uid, false); }),
            _RBtn(Icons.draw_outlined, 'Cho phép vẽ', () { Navigator.pop(context); ref.read(classroomSessionProvider.notifier).setStudentCanDraw(true); }),
            _RBtn(Icons.do_not_touch_outlined, 'Thu quyền vẽ', () { Navigator.pop(context); ref.read(classroomSessionProvider.notifier).setStudentCanDraw(false); }),
          ]),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () { Navigator.pop(context); _showFullscreen(uid); },
            icon: const Icon(Icons.fullscreen, color: Colors.white70),
            label: const Text('Xem toàn màn hình camera HS',
                style: TextStyle(color: Colors.white70)),
            style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 44),
                side: const BorderSide(color: Color(0xFF334155))),
          ),
        ]),
      ),
    );
  }

  void _showFullscreen(int uid) {
    final engine = ref.read(classroomViewModelProvider.notifier).engine;
    if (engine == null) return;
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white,
            title: Text('Camera HS (uid $uid)')),
        body: AgoraVideoView(controller: VideoViewController.remote(
          rtcEngine: engine,
          canvas: VideoCanvas(uid: uid),
          connection: RtcConnection(channelId: widget.channelName),
        )),
      ),
    ));
  }

  void _showDocSheet() {
    // Chuyển sang tab Tài liệu (index 1)
    _tabCtrl.animateTo(1);
  }

  Future<void> _shareLink() async {
    final ctrl = TextEditingController();
    await showDialog(context: context, builder: (_) => AlertDialog(
      backgroundColor: const Color(0xFF1e293b),
      title: const Text('Nhập link', style: TextStyle(color: Colors.white)),
      content: TextField(controller: ctrl, autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(hintText: 'https://',
              hintStyle: TextStyle(color: Colors.white30))),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context),
            child: const Text('Huỷ', style: TextStyle(color: Color(0xFF94a3b8)))),
        FilledButton(onPressed: () {
          final link = ctrl.text.trim(); Navigator.pop(context);
          if (link.isNotEmpty) {
            setState(() => _msgs.add(_ChatMsg(
                sender: ref.read(authStateStreamProvider).value?.displayName ?? 'GV',
                text: '📎 $link', isAI: false, isMe: true, time: DateTime.now())));
            _scrollChat(); _tabCtrl.animateTo(1);
          }
        }, child: const Text('Chia sẻ')),
      ],
    ));
  }
}

// ── Extracted stateless widgets ───────────────────────────────
class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, required this.elapsed,
    required this.connected, required this.channelName,
    required this.chatOpen, required this.unread,
    required this.isLandscape, required this.onChatToggle});
  final String title, elapsed, channelName;
  final AgoraConnected? connected;
  final bool chatOpen, isLandscape;
  final int unread;
  final VoidCallback onChatToggle;

  @override
  Widget build(BuildContext context) => Container(
    height: isLandscape ? 28 : 44,
    padding: EdgeInsets.symmetric(horizontal: isLandscape ? 8 : 12),
    color: const Color(0xFF080e1d),
    child: Row(children: [
      Expanded(child: Text(title, style: TextStyle(color: Colors.white,
          fontWeight: FontWeight.w700, fontSize: isLandscape ? 11 : 13),
          maxLines: 1, overflow: TextOverflow.ellipsis)),
      // Landscape: chỉ hiện đồng hồ nhỏ, ẩn LIVE badge
      if (!isLandscape) ...[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(8)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.access_time, size: 12, color: Colors.white54),
            const SizedBox(width: 4),
            Text(elapsed, style: const TextStyle(color: Colors.white70,
                fontSize: 12, fontFamily: 'monospace')),
          ]),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
              color: connected != null ? Colors.red : Colors.grey[700],
              borderRadius: BorderRadius.circular(6)),
          child: Text(connected != null ? '● LIVE' : '○ ...',
              style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800)),
        ),
      ] else ...[
        Text(elapsed, style: const TextStyle(color: Colors.white38,
            fontSize: 9, fontFamily: 'monospace')),
        const SizedBox(width: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
              color: connected != null ? Colors.red : Colors.grey[700],
              borderRadius: BorderRadius.circular(4)),
          child: Text(connected != null ? 'LIVE' : '...',
              style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.w800)),
        ),
      ],
      if (isLandscape) Stack(children: [
        IconButton(icon: const Icon(Icons.chat_bubble_outline, color: Colors.white70, size: 20),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: onChatToggle),
        if (unread > 0) Positioned(top: 4, right: 4, child: Container(
            width: 12, height: 12,
            decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
            child: Center(child: Text('$unread',
                style: const TextStyle(color: Colors.white, fontSize: 7))))),
      ]),
      if (!isLandscape) IconButton(
        icon: const Icon(Icons.copy_outlined, size: 16, color: Colors.white38),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
        onPressed: () {
          Clipboard.setData(ClipboardData(text: channelName));
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('Đã sao chép ID phòng'), duration: Duration(seconds: 1),
              behavior: SnackBarBehavior.floating));
        },
      ),
    ]),
  );
}

class _Portrait extends StatefulWidget {
  const _Portrait({required this.user, required this.agora, required this.session,
    required this.connected, required this.engine, required this.strokes,
    required this.canDraw, required this.isTeacher, required this.isSyncing,
    required this.tabCtrl, required this.myId, required this.aiLoading,
    required this.chatScroll, required this.chatCtrl, required this.unread,
    required this.onSend, required this.onRemoteTap,
    required this.sessionId, required this.channelName, required this.onRetry,
    this.onToggleDraw});
  final dynamic user, agora, session, connected, engine;
  final AsyncValue<List<WhiteboardStrokeEntity>> strokes;
  final bool canDraw, isTeacher, isSyncing, aiLoading;
  final TabController tabCtrl;
  final String myId;
  final ScrollController chatScroll;
  final TextEditingController chatCtrl;
  final int unread;
  final VoidCallback onSend, onRetry;
  final VoidCallback? onToggleDraw;
  final void Function(int)? onRemoteTap;
  final String sessionId, channelName;
  @override State<_Portrait> createState() => _PortraitState();
}

class _PortraitState extends State<_Portrait> {

  @override
  Widget build(BuildContext context) {
    final isChat  = widget.tabCtrl.index == 2;
    final isBoard = widget.tabCtrl.index == 0;
    final hasToolbar = (widget.canDraw || widget.isTeacher) && isBoard;

    // Fullscreen: chỉ hiện tab content, không có video strip/toolbar/bottombar
    return Stack(children: [
      Positioned.fill(child: Column(children: [
        // Video strip gốc
        _VideoStrip(engine: widget.engine, connected: widget.connected,
            localName: widget.user?.displayName, isTeacher: widget.isTeacher,
            channelId: widget.channelName, horizontal: true, onRemoteTap: widget.onRemoteTap),
        // TabBar gốc
        Container(color: const Color(0xFF080e1d), child: TabBar(
          controller: widget.tabCtrl,
          onTap: (_) => setState(() {}),
          indicatorColor: const Color(0xFF3b82f6),
          labelColor: Colors.white, unselectedLabelColor: Colors.white38,
          labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          tabs: [
            const Tab(text: '📋 Bảng vẽ'),
            const Tab(text: '📄 Tài liệu'),
            Tab(child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Text('💬 Chat'),
              if (widget.unread > 0) ...[const SizedBox(width: 4), Container(
                  width: 16, height: 16,
                  decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                  child: Center(child: Text('\${widget.unread}',
                      style: const TextStyle(color: Colors.white, fontSize: 9))))],
            ])),
          ],
        )),
        // Tab content + overlay buttons
        Expanded(child: Stack(children: [
          Positioned.fill(child: TabBarView(controller: widget.tabCtrl,
              physics: const NeverScrollableScrollPhysics(), children: [
                _BoardArea(agora: widget.agora, strokes: widget.strokes,
                    canDraw: widget.canDraw, isSyncing: widget.isSyncing,
                    sessionId: widget.sessionId, onRetry: widget.onRetry,
                    isScreenSharing: (widget.session as dynamic)?.isScreenSharing == true),
                DocPanel(sessionId: widget.sessionId, isTeacher: widget.isTeacher),
                _ChatPanel(sessionId: widget.sessionId, aiLoading: widget.aiLoading,
                    chatScroll: widget.chatScroll, chatCtrl: widget.chatCtrl,
                    onSend: widget.onSend, myId: (widget.user as dynamic)?.id ?? ''),
              ])),
          // Toolbar ⋮ overlay — góc dưới phải, ẩn khi Chat
          if (hasToolbar) _ToolbarOverlay(
            sessionId: widget.sessionId, isTeacher: widget.isTeacher,
            session: widget.session, onToggleDraw: widget.onToggleDraw,
            bottom: true,
          ),
        ])),
      ])),
    ]);
  }
}


class _Landscape extends StatefulWidget {
  const _Landscape({required this.user, required this.agora, required this.session,
    required this.connected, required this.engine, required this.strokes,
    required this.canDraw, required this.isTeacher, required this.isSyncing,
    required this.chatOpen, required this.myId, required this.aiLoading,
    required this.chatScroll, required this.chatCtrl, required this.onSend,
    required this.onRemoteTap, required this.sessionId, required this.channelName,
    required this.onRetry, required this.tabCtrl, this.onToggleDraw});
  final dynamic user, agora, session, connected, engine;
  final AsyncValue<List<WhiteboardStrokeEntity>> strokes;
  final bool canDraw, isTeacher, isSyncing, chatOpen, aiLoading;
  final String myId;
  final TabController tabCtrl;
  final ScrollController chatScroll;
  final TextEditingController chatCtrl;
  final VoidCallback onSend, onRetry;
  final VoidCallback? onToggleDraw;
  final void Function(int)? onRemoteTap;
  final String sessionId, channelName;
  @override State<_Landscape> createState() => _LandscapeState();
}

class _LandscapeState extends State<_Landscape> {

  void _pushFullscreen(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _FullscreenPage(
        tabCtrl:      widget.tabCtrl,
        agora:        widget.agora,
        strokes:      widget.strokes,
        canDraw:      widget.canDraw,
        isSyncing:    widget.isSyncing,
        sessionId:    widget.sessionId,
        isTeacher:    widget.isTeacher,
        myId:         widget.myId,
        session:      widget.session,
        aiLoading:    widget.aiLoading,
        chatScroll:   widget.chatScroll,
        chatCtrl:     widget.chatCtrl,
        onSend:       widget.onSend,
        onToggleDraw: widget.onToggleDraw,
        onRetry:      widget.onRetry,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final isChat  = widget.tabCtrl.index == 2;
    final isBoard = widget.tabCtrl.index == 0;
    final hasToolbar = (widget.canDraw || widget.isTeacher) && isBoard;

    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // ── Nội dung chính ────────────────────────────────────────
      Expanded(child: Column(children: [
        PreferredSize(
          preferredSize: const Size.fromHeight(32),
          child: Container(color: const Color(0xFF080e1d), child: TabBar(
            controller: widget.tabCtrl,
            onTap: (_) => setState(() {}),
            indicatorColor: const Color(0xFF3b82f6),
            labelColor: Colors.white, unselectedLabelColor: Colors.white38,
            labelPadding: const EdgeInsets.symmetric(horizontal: 8),
            labelStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
            tabs: const [
              Tab(height: 32, text: 'Bảng'),
              Tab(height: 32, text: 'Tài liệu'),
              Tab(height: 32, text: 'Chat'),
            ],
          )),
        ),
        // Tab content với toolbar overlay ⋮
        Expanded(child: Stack(children: [
          Positioned.fill(child: TabBarView(
            controller: widget.tabCtrl,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _BoardArea(agora: widget.agora, strokes: widget.strokes,
                  canDraw: widget.canDraw, isSyncing: widget.isSyncing,
                  sessionId: widget.sessionId, onRetry: widget.onRetry,
                  isScreenSharing: (widget.session as dynamic)?.isScreenSharing == true),
              DocPanel(sessionId: widget.sessionId, isTeacher: widget.isTeacher),
              _ChatPanel(sessionId: widget.sessionId, myId: widget.myId,
                  aiLoading: widget.aiLoading, chatScroll: widget.chatScroll,
                  chatCtrl: widget.chatCtrl, onSend: widget.onSend),
            ],
          )),

          // Toolbar ⋮ overlay — dùng _ToolbarOverlay widget chung
          if (hasToolbar) _ToolbarOverlay(
            sessionId: widget.sessionId, isTeacher: widget.isTeacher,
            session: widget.session, onToggleDraw: widget.onToggleDraw,
            bottom: false,
          ),
        ])),
      ])),
      // ── Video strip nhỏ gọn 60px ─────────────────────────────
      SizedBox(width: 90, child: _VideoStrip(
          engine: widget.engine, connected: widget.connected,
          localName: widget.user?.displayName, isTeacher: widget.isTeacher,
          channelId: widget.channelName, horizontal: false,
          onRemoteTap: widget.onRemoteTap)),
    ]);
  }
}


class _BoardArea extends StatelessWidget {
  const _BoardArea({required this.agora, required this.strokes,
    required this.canDraw, required this.isSyncing,
    required this.sessionId, required this.onRetry,
    this.isScreenSharing = false});
  final dynamic agora;
  final AsyncValue<List<WhiteboardStrokeEntity>> strokes;
  final bool canDraw, isSyncing, isScreenSharing;
  final String sessionId;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Stack(children: [
    Positioned.fill(child: _boardContent(context)),
    // Screen share overlay đè lên khi đang share
    if (isScreenSharing)
      Positioned.fill(child: Container(
        color: const Color(0xFF0d1117),
        child: const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.screen_share, color: Color(0xFF3b82f6), size: 48),
          SizedBox(height: 12),
          Text('Đang chia sẻ màn hình...', style: TextStyle(color: Colors.white70, fontSize: 14)),
          SizedBox(height: 4),
          Text('Bấm "Dừng" để kết thúc', style: TextStyle(color: Colors.white38, fontSize: 12)),
        ])),
      )),
    if (isSyncing) const Positioned(top: 8, right: 8, child: _SyncBadge()),
    if (agora is AgoraError) Positioned(bottom: 8, left: 8, right: 8,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.red.withOpacity(0.85),
              borderRadius: BorderRadius.circular(10)),
          child: Row(children: [
            const Icon(Icons.error_outline, color: Colors.white, size: 16),
            const SizedBox(width: 6),
            Expanded(child: Text((agora as AgoraError).message,
                style: const TextStyle(color: Colors.white, fontSize: 11))),
            GestureDetector(onTap: onRetry, child: const Text('Thử lại',
                style: TextStyle(color: Colors.white, fontSize: 11,
                    decoration: TextDecoration.underline))),
          ]),
        )),
  ]);

  Widget _boardContent(BuildContext context) {
    if (agora is AgoraJoining || agora is AgoraIdle) return const ColoredBox(color: Colors.white,
        child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircularProgressIndicator(color: Color(0xFF3b82f6)),
          SizedBox(height: 10),
          Text('Đang kết nối...', style: TextStyle(color: Colors.black54)),
        ])));
    return strokes.when(
      loading: () => const ColoredBox(color: Colors.white,
          child: Center(child: CircularProgressIndicator(color: Color(0xFF3b82f6)))),
      error: (e, _) => ColoredBox(color: Colors.white,
          child: Center(child: Text('Lỗi bảng: $e',
              style: const TextStyle(color: Colors.black54)))),
      data: (list) => WhiteboardCanvas(sessionId: sessionId, strokes: list, readonly: !canDraw),
    );
  }
}


// ── Document Panel ────────────────────────────────────────────
class _ChatPanel extends StatefulWidget {
  const _ChatPanel({required this.sessionId, required this.aiLoading,
    required this.chatScroll, required this.chatCtrl, required this.onSend,
    required this.myId});
  final String sessionId, myId;
  final bool aiLoading;
  final ScrollController chatScroll;
  final TextEditingController chatCtrl;
  final VoidCallback onSend;
  @override
  State<_ChatPanel> createState() => _ChatPanelState();
}
class _ChatPanelState extends State<_ChatPanel> {
  @override
  Widget build(BuildContext context) {
    final stream = FirebaseFirestore.instance
        .collection('sessions')
        .doc(widget.sessionId)
        .collection('messages')
        .orderBy('time', descending: false)
        .snapshots();

    return Container(
      color: const Color(0xFF0d1526),
      child: Column(children: [
        Expanded(child: StreamBuilder(
          stream: stream,
          builder: (context, snapshot) {
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator(color: Color(0xFF3b82f6)));
            }
            final docs = snapshot.data!.docs;
            // Auto scroll
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (widget.chatScroll.hasClients) {
                widget.chatScroll.animateTo(
                  widget.chatScroll.position.maxScrollExtent,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOut,
                );
              }
            });
            if (docs.isEmpty) {
              return const Center(
                  child: Text('Chưa có tin nhắn', style: TextStyle(color: Colors.white38, fontSize: 12)));
            }
            return ListView.builder(
              controller: widget.chatScroll,
              itemCount: docs.length + (widget.aiLoading ? 1 : 0),
              itemBuilder: (_, i) {
                if (i == docs.length) return _TypingIndicator();
                final d = docs[i].data();
                final isMe = d['senderId'] == widget.myId;
                final isAI = d['isAI'] == true;
                final sender = d['sender'] as String? ?? '';
                final text   = d['text']   as String? ?? '';
                final time   = (d['time'] as Timestamp?)?.toDate() ?? DateTime.now();
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  child: Column(crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2, left: 4, right: 4),
                      child: Text('$sender · ${time.hour.toString().padLeft(2,'0')}:${time.minute.toString().padLeft(2,'0')}',
                          style: TextStyle(color: isAI ? const Color(0xFF60a5fa) : Colors.white38, fontSize: 9)),
                    ),
                    Container(
                      constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                          color: isAI ? const Color(0xFF1a2744) : isMe ? const Color(0xFF2563eb) : const Color(0xFF1e293b),
                          borderRadius: BorderRadius.circular(12),
                          border: isAI ? Border.all(color: const Color(0xFF3b82f6).withValues(alpha: 0.3)) : null),
                      child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 12)),
                    ),
                  ]),
                );
              },
            );
          },
        )),
        Container(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
          decoration: const BoxDecoration(color: Color(0xFF080e1d),
              border: Border(top: BorderSide(color: Color(0xFF1e2d40)))),
          child: Row(children: [
            Expanded(child: TextField(
              controller: widget.chatCtrl,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                hintText: '@trợ giảng [câu hỏi] hoặc nhắn tin...',
                hintStyle: const TextStyle(color: Colors.white30, fontSize: 12),
                filled: true, fillColor: const Color(0xFF1e293b),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none),
              ),
              onSubmitted: (_) => widget.onSend(),
              textInputAction: TextInputAction.send,
            )),
            const SizedBox(width: 6),
            InkWell(onTap: widget.onSend, borderRadius: BorderRadius.circular(20),
                child: Container(width: 36, height: 36,
                    decoration: BoxDecoration(color: const Color(0xFF2563eb), borderRadius: BorderRadius.circular(20)),
                    child: const Icon(Icons.send, color: Colors.white, size: 16))),
          ]),
        ),
      ]),
    );
  }
}

class _VideoStrip extends StatelessWidget {
  const _VideoStrip({required this.engine, required this.connected,
    required this.localName, required this.isTeacher,
    required this.channelId, required this.horizontal, this.onRemoteTap});
  final dynamic engine, connected;
  final String? localName;
  final bool isTeacher, horizontal;
  final String channelId;
  final void Function(int)? onRemoteTap;

  @override
  Widget build(BuildContext context) {
    final uids = (connected as AgoraConnected?)?.remoteUids ?? <int>[];
    final localTile = _tile(0, true, isTeacher,
        (connected as AgoraConnected?)?.localVideoMuted ?? false,
        (connected as AgoraConnected?)?.localAudioMuted ?? false, null);
    final remoteTiles = uids.isEmpty
        ? [_tile(-1, false, !isTeacher, false, false, null)]
        : uids.map((uid) => GestureDetector(
        onTap: () => onRemoteTap?.call(uid),
        child: _tile(uid, false, !isTeacher, false, false, null))).toList();

    if (horizontal) {
      return Container(height: 68, color: const Color(0xFF080e1d),
          child: ListView(scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              children: [localTile, ...remoteTiles]));
    }
    return Container(width: 90, color: const Color(0xFF080e1d),
        child: ListView(children: [localTile, ...remoteTiles]));
  }

  Widget _tile(int uid, bool isLocal, bool isTch, bool vMuted, bool aMuted, VoidCallback? onTap) {
    final child = engine != null && uid >= 0
        ? (isLocal
        ? VideoTile(uid: 0, engine: engine, channelId: channelId, isLocal: true,
        name: localName, isTeacher: isTch, isVideoMuted: vMuted, isMuted: aMuted)
        : VideoTile(uid: uid, engine: engine, channelId: channelId, isLocal: false,
        isTeacher: isTch))
        : null;
    if (horizontal) {
      return Container(width: 96, margin: const EdgeInsets.only(right: 6),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(8),
              border: Border.all(color: isTch ? Colors.orange.withValues(alpha: 0.6)
                  : isLocal ? const Color(0xFF2563eb) : const Color(0xFF334155), width: 1.5),
              color: const Color(0xFF1e293b)),
          clipBehavior: Clip.antiAlias,
          child: child ?? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.person_outline, color: Color(0xFF334155), size: 20),
            Text('Chờ...', style: TextStyle(color: Color(0xFF334155), fontSize: 8)),
          ])));
    }
    return Container(margin: const EdgeInsets.fromLTRB(5, 5, 5, 0), height: 74,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8),
            border: Border.all(color: isTch ? Colors.orange.withValues(alpha: 0.6)
                : isLocal ? const Color(0xFF2563eb) : const Color(0xFF334155), width: 1.5),
            color: const Color(0xFF1e293b)),
        clipBehavior: Clip.antiAlias,
        child: child ?? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.person_outline, color: Color(0xFF334155), size: 18),
          Text('Chờ...', style: TextStyle(color: Color(0xFF334155), fontSize: 8)),
        ])));
  }
}


class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.agora, required this.session,
    required this.isTeacher, required this.connected,
    required this.onLeave, required this.onToggleAudio,
    required this.onToggleVideo, required this.onScreenShare, required this.onDoc});
  final dynamic agora, session, connected;
  final bool isTeacher;
  final VoidCallback onLeave, onToggleAudio, onToggleVideo, onScreenShare, onDoc;

  @override
  Widget build(BuildContext context) {
    final c = connected as AgoraConnected?;
    return Container(
      color: const Color(0xFF080e1d),
      padding: const EdgeInsets.fromLTRB(10, 5, 10, 8),
      child: Row(children: [
        _CtrlBtn(icon: c?.localAudioMuted == true ? Icons.mic_off : Icons.mic,
            label: c?.localAudioMuted == true ? 'Tắt' : 'Mic',
            red: c?.localAudioMuted == true,
            onTap: c != null ? onToggleAudio : null),
        const SizedBox(width: 6),
        _CtrlBtn(icon: c?.localVideoMuted == true ? Icons.videocam_off : Icons.videocam,
            label: c?.localVideoMuted == true ? 'Tắt' : 'Camera',
            red: c?.localVideoMuted == true,
            onTap: c != null ? onToggleVideo : null),
        if (isTeacher) ...[
          const SizedBox(width: 6),
          _CtrlBtn(icon: session.isScreenSharing ? Icons.stop_screen_share_outlined : Icons.screen_share_outlined,
              label: session.isScreenSharing ? 'Dừng' : 'Màn hình',
              active: session.isScreenSharing, onTap: onScreenShare),
          const SizedBox(width: 6),
          _CtrlBtn(icon: Icons.upload_file_outlined, label: 'Tài liệu', onTap: onDoc),
        ],
        const Spacer(),
        GestureDetector(onTap: onLeave,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(color: Colors.red, borderRadius: BorderRadius.circular(24)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.call_end, color: Colors.white, size: 18),
                const SizedBox(width: 5),
                Text(isTeacher ? 'Kết thúc' : 'Rời phòng',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
              ]),
            )),
      ]),
    );
  }
}

class _CtrlBtn extends StatelessWidget {
  const _CtrlBtn({required this.icon, required this.label, required this.onTap,
    this.red = false, this.active = false});
  final IconData icon; final String label;
  final bool red, active; final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(onTap: onTap,
      child: Opacity(opacity: onTap == null ? 0.35 : 1.0,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            AnimatedContainer(duration: const Duration(milliseconds: 180),
                width: 42, height: 42,
                decoration: BoxDecoration(
                    color: red ? Colors.red.withValues(alpha: 0.2)
                        : active ? const Color(0xFF2563eb).withValues(alpha: 0.2)
                        : Colors.white.withValues(alpha: 0.07),
                    shape: BoxShape.circle),
                child: Icon(icon, size: 19,
                    color: red ? Colors.redAccent : active ? const Color(0xFF60a5fa) : Colors.white70)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(color: Color(0xFF64748b), fontSize: 9)),
          ])));
}

class _RBtn extends StatelessWidget {
  const _RBtn(this.icon, this.label, this.onTap);
  final IconData icon; final String label; final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(onTap: onTap,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 52, height: 52,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.07), shape: BoxShape.circle),
            child: Icon(icon, size: 22, color: Colors.white70)),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(color: Color(0xFF94a3b8), fontSize: 9), textAlign: TextAlign.center),
      ]));
}

class _SyncBadge extends StatelessWidget {
  const _SyncBadge();
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(16)),
      child: const Row(mainAxisSize: MainAxisSize.min, children: [
        SizedBox(width: 10, height: 10,
            child: CircularProgressIndicator(strokeWidth: 1.5, color: Colors.white60)),
        SizedBox(width: 6),
        Text('Đang đồng bộ...', style: TextStyle(color: Colors.white60, fontSize: 10)),
      ]));
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.msg, required this.isMe});
  final _ChatMsg msg; final bool isMe;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: Column(crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(bottom: 2, left: 4, right: 4),
            child: Text('${msg.sender} · ${msg.time.hour.toString().padLeft(2,'0')}:${msg.time.minute.toString().padLeft(2,'0')}',
                style: TextStyle(color: msg.isAI ? const Color(0xFF60a5fa) : Colors.white38, fontSize: 9))),
        Container(
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.72),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
                color: msg.isAI ? const Color(0xFF1a2744) : isMe ? const Color(0xFF2563eb) : const Color(0xFF1e293b),
                borderRadius: BorderRadius.circular(12),
                border: msg.isAI ? Border.all(color: const Color(0xFF3b82f6).withValues(alpha: 0.3)) : null),
            child: Text(msg.text, style: const TextStyle(color: Colors.white, fontSize: 12))),
      ]));
}

class _TypingIndicator extends StatefulWidget {
  @override State<_TypingIndicator> createState() => _TState();
}
class _TState extends State<_TypingIndicator> with SingleTickerProviderStateMixin {
  late AnimationController _c; late Animation<double> _a;
  @override void initState() { super.initState(); _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true); _a = Tween<double>(begin: 0.3, end: 1.0).animate(_c); }
  @override void dispose() { _c.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: AnimatedBuilder(animation: _a, builder: (_, __) => Opacity(opacity: _a.value,
          child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(color: const Color(0xFF1a2744), borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF3b82f6).withValues(alpha: 0.3))),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.auto_awesome, size: 12, color: Color(0xFF60a5fa)), SizedBox(width: 5),
                Text('Trợ giảng đang suy nghĩ...', style: TextStyle(color: Color(0xFF60a5fa), fontSize: 11)),
              ])))));
}

// ── Trang fullscreen — push qua Navigator để truly fullscreen ─────
class _FullscreenPage extends StatefulWidget {
  const _FullscreenPage({
    required this.tabCtrl, required this.agora, required this.strokes,
    required this.canDraw, required this.isSyncing, required this.sessionId,
    required this.isTeacher, required this.myId, required this.session,
    required this.aiLoading, required this.chatScroll, required this.chatCtrl,
    required this.onSend, required this.onRetry,
    this.onToggleDraw,
  });
  final TabController tabCtrl;
  final dynamic agora, session;
  final AsyncValue<List<WhiteboardStrokeEntity>> strokes;
  final bool canDraw, isSyncing, isTeacher, aiLoading;
  final String sessionId, myId;
  final ScrollController chatScroll;
  final TextEditingController chatCtrl;
  final VoidCallback onSend, onRetry;
  final VoidCallback? onToggleDraw;
  @override State<_FullscreenPage> createState() => _FullscreenPageState();
}

class _FullscreenPageState extends State<_FullscreenPage> {
  @override
  Widget build(BuildContext context) {
    final isBoard = widget.tabCtrl.index == 0;
    final hasToolbar = (widget.canDraw || widget.isTeacher) && isBoard;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(child: Stack(children: [
        Positioned.fill(child: TabBarView(
          controller: widget.tabCtrl,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            _BoardArea(agora: widget.agora, strokes: widget.strokes,
                canDraw: widget.canDraw, isSyncing: widget.isSyncing,
                sessionId: widget.sessionId, onRetry: widget.onRetry,
                isScreenSharing: (widget.session as dynamic)?.isScreenSharing == true),
            DocPanel(sessionId: widget.sessionId, isTeacher: widget.isTeacher),
            _ChatPanel(sessionId: widget.sessionId, myId: widget.myId,
                aiLoading: widget.aiLoading, chatScroll: widget.chatScroll,
                chatCtrl: widget.chatCtrl, onSend: widget.onSend),
          ],
        )),
        // Toolbar ⋮ — góc trên phải, chỉ ở tab Bảng
        if (hasToolbar) _ToolbarOverlay(
          sessionId: widget.sessionId, isTeacher: widget.isTeacher,
          session: widget.session, onToggleDraw: widget.onToggleDraw,
          bottom: false,
        ),
        // Nút thu nhỏ — góc dưới phải, không bị đè bởi toolbar
        Positioned(bottom: 8, right: 8,
            child: _OverlayBtn(icon: Icons.fullscreen_exit, active: true,
                onTap: () => Navigator.of(context).pop())),
      ])),
    );
  }
}


// ── Overlay button nhỏ (fullscreen, collapse) ─────────────────────
class _OverlayBtn extends StatelessWidget {
  const _OverlayBtn({required this.icon, required this.onTap, this.active = false});
  final IconData icon;
  final VoidCallback onTap;
  final bool active;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 28, height: 28,
      decoration: BoxDecoration(
        color: active ? const Color(0xFF2563eb) : Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Icon(icon, color: Colors.white, size: 15),
    ),
  );
}

// ── Toolbar ⋮ overlay — dùng chung portrait & landscape ───────────
class _ToolbarOverlay extends StatefulWidget {
  const _ToolbarOverlay({
    required this.sessionId, required this.isTeacher,
    required this.session, this.onToggleDraw, this.bottom = false});
  final String sessionId;
  final bool isTeacher, bottom;
  final dynamic session;
  final VoidCallback? onToggleDraw;
  @override State<_ToolbarOverlay> createState() => _ToolbarOverlayState();
}

class _ToolbarOverlayState extends State<_ToolbarOverlay> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final screenW = MediaQuery.of(context).size.width;
    // FIX: không giới hạn width — để SingleChildScrollView cuộn ngang tự do
    // Toolbar có thể rộng hơn màn hình trên điện thoại nhỏ
    final panelW  = (screenW - 24).clamp(200.0, 600.0);

    // Nút ⋮
    final btn = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _open = !_open),
      child: Container(
        width: 32, height: 32,
        decoration: BoxDecoration(
          color: _open
              ? const Color(0xFF2563eb)
              : Colors.black.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: _open
                  ? const Color(0xFF3b82f6)
                  : Colors.white.withValues(alpha: 0.2)),
        ),
        child: const Icon(Icons.more_vert, color: Colors.white, size: 16),
      ),
    );

    if (widget.bottom) {
      // Portrait: nút góc dưới phải, panel mở lên
      return Positioned(
        bottom: 8, right: 8,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_open) ...[
              Container(
                width: panelW,
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF1e293b),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFF334155)),
                  boxShadow: [BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 10, offset: const Offset(0, 3))],
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                  child: WhiteboardToolbar(
                      sessionId: widget.sessionId,
                      isTeacher: widget.isTeacher,
                      studentCanDraw: widget.session.studentCanDraw,
                      onToggleStudentDraw: widget.onToggleDraw),
                ),
              ),
            ],
            btn,
          ],
        ),
      );
    }

    // Landscape: nút góc trên phải, panel mở xuống
    return Positioned(
      top: 6, right: 6,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          btn,
          if (_open) ...[
            Container(
              width: panelW,
              margin: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF1e293b),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF334155)),
                boxShadow: [BoxShadow(
                    color: Colors.black.withValues(alpha: 0.5),
                    blurRadius: 10, offset: const Offset(0, 3))],
              ),
              // FIX: thêm SingleChildScrollView để toolbar không bị cắt trên landscape
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                child: WhiteboardToolbar(
                    sessionId: widget.sessionId,
                    isTeacher: widget.isTeacher,
                    studentCanDraw: widget.session.studentCanDraw,
                    onToggleStudentDraw: widget.onToggleDraw),
              ),
            ),
          ],
        ],
      ),
    );
  }
}


class _DocOpt extends StatelessWidget {
  const _DocOpt(this.icon, this.title, this.sub, this.onTap);
  final IconData icon; final String title, sub; final VoidCallback onTap;
  @override Widget build(BuildContext context) => GestureDetector(onTap: onTap,
      child: Container(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: const Color(0xFF0f172a), borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF334155))),
          child: Row(children: [
            Container(padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(color: const Color(0xFF3b82f6).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(7)),
                child: Icon(icon, color: const Color(0xFF3b82f6), size: 16)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
              Text(sub, style: const TextStyle(color: Colors.white38, fontSize: 10)),
            ])),
            const Icon(Icons.chevron_right, color: Colors.white24, size: 15),
          ])));
}