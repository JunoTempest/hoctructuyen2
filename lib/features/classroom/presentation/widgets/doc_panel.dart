// lib/features/classroom/presentation/widgets/doc_panel.dart

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Web-only: JS interop, pdf.js, showOpenFilePicker — conditional để không crash Android
import 'doc_panel_web.dart'
if (dart.library.io) 'doc_panel_stub.dart';

// DocViewerWidget: xem PDF/PPTX/ảnh đa nền tảng (web + mobile)
import 'doc_viewer_widget.dart';

import '../providers/classroom_provider.dart';
import '../../../../core/di/firebase_providers.dart';
import '../providers/whiteboard_provider.dart';
import '../../domain/entities/whiteboard_stroke_entity.dart';
import 'whiteboard_canvas.dart';
import 'toolbar_widget.dart';


class DocPanel extends ConsumerStatefulWidget {
  const DocPanel({super.key, required this.sessionId, required this.isTeacher});
  final String sessionId;
  final bool isTeacher;
  @override
  ConsumerState<DocPanel> createState() => _DocPanelState();
}

class _DocPanelState extends ConsumerState<DocPanel> {
  bool      _uploading = false;
  double    _pct       = 0;
  _DocItem? _viewing;
  bool      _drawMode   = false;
  bool      _fullscreen = false;
  double    _zoom       = 1.0;   // GV chỉnh → sync HS
  double    _scroll     = 0.0;   // GV scroll → sync HS
  int       _currentPage = 0;   // trang hiện tại để tách strokes theo trang
  late final Stream<QuerySnapshot> _stream;

  @override
  void initState() {
    super.initState();
    _stream = FirebaseFirestore.instance
        .collection('sessions').doc(widget.sessionId)
        .collection('documents').snapshots();
  }

  Future<void> _upload() async {
    final picked = await pickDocFileWeb();
    if (picked == null) return;
    setState(() { _uploading = true; _pct = 0; });
    try {
      final bytes = picked.bytes;
      final ext   = picked.name.contains('.') ? picked.name.split('.').last.toLowerCase() : '';
      if (bytes.length > 100 * 1024 * 1024) { _snack('Tối đa 100MB', error: true); return; }
      final path = 'sessions/${widget.sessionId}/docs/'
          '${DateTime.now().millisecondsSinceEpoch}_${picked.name}';
      final ref  = FirebaseStorage.instance.ref(path);
      final task = ref.putData(bytes, SettableMetadata(contentType: _mime(ext)));
      task.snapshotEvents.listen((s) {
        if (mounted) setState(() => _pct = s.bytesTransferred / s.totalBytes);
      });
      await task;
      final url = await ref.getDownloadURL();
      await FirebaseFirestore.instance
          .collection('sessions').doc(widget.sessionId)
          .collection('documents').add({
        'name': picked.name, 'extension': ext, 'size': bytes.length,
        'downloadUrl': url, 'storagePath': path,
        'uploadedAt': FieldValue.serverTimestamp(),
      });
      _snack('Đã tải lên "${picked.name}"');
    } catch (e) { _snack('Lỗi: $e', error: true); }
    finally { if (mounted) setState(() { _uploading = false; _pct = 0; }); }
  }

  static String _mime(String ext) => switch (ext) {
    'pdf'  => 'application/pdf',
    'png'  => 'image/png',
    'jpg' || 'jpeg' => 'image/jpeg',
    'pptx' => 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'docx' => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    _ => 'application/octet-stream',
  };

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: error ? Colors.red : const Color(0xFF16a34a),
    ));
  }

  Future<void> _delete(DocumentReference docRef, String? storagePath) async {
    if (storagePath != null) {
      try { await FirebaseStorage.instance.ref(storagePath).delete(); } catch (_) {}
    }
    docRef.delete();
    if (_viewing?.id == docRef.id) setState(() => _viewing = null);
  }

  @override
  Widget build(BuildContext context) {
    final session  = ref.watch(classroomSessionProvider);
    final canDraw  = widget.isTeacher || session.studentCanDraw;
    final land     = MediaQuery.of(context).orientation == Orientation.landscape;

    // Key riêng theo từng tài liệu + trang → nét vẽ không lẫn nhau
    final viewingId   = _viewing?.id ?? 'none';
    final docSessionId = '${widget.sessionId}_doc_${viewingId}_$_currentPage';
    final strokes  = ref.watch(boardStrokesProvider(docSessionId));

    // HS: tự động mở tài liệu mà GV đang chiếu
    if (!widget.isTeacher && session.syncDocId != null
        && _viewing?.id != session.syncDocId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        FirebaseFirestore.instance
            .collection('sessions').doc(widget.sessionId)
            .collection('documents').doc(session.syncDocId).get()
            .then((snap) {
          if (!snap.exists || !mounted) return;
          final d = snap.data()!;
          final url = d['downloadUrl'] as String?;
          setState(() {
            _viewing = _DocItem(
              id: snap.id, name: d['name'] as String? ?? '',
              ext: (d['extension'] as String? ?? '').toLowerCase(),
              size: d['size'] as int? ?? 0,
              downloadUrl: url,
              bytes: Uint8List(0),
            );
            _currentPage = 0;
          });
        }).catchError((_) {});
      });
    }

    // GV dùng local _zoom/_scroll, HS follow từ Firestore
    final zoom   = widget.isTeacher ? _zoom   : session.syncDocZoom;
    final scroll = widget.isTeacher ? _scroll : session.syncDocScroll;

    final viewer = _DocViewer(
      key:          ValueKey(_viewing?.id ?? 'empty'),
      item:         _viewing,
      drawMode:     _drawMode && canDraw,
      canDraw:      canDraw,
      isFullscreen: _fullscreen,
      isTeacher:    widget.isTeacher,
      zoom:         zoom,
      syncScroll:   scroll,
      syncPage:     widget.isTeacher ? null : session.syncDocPage,
      onPageChanged: (page) {
        setState(() => _currentPage = page);
        if (widget.isTeacher) {
          ref.read(classroomSessionProvider.notifier).syncTeacherView(
            ref.read(firebaseFirestoreProvider),
            widget.sessionId, tab: 1,
            docId: _viewing?.id, docPage: page, docZoom: _zoom,
          );
        }
      },
      sessionId:    docSessionId,
      strokes:      strokes,
      onClose:      widget.isTeacher ? () => setState(() { _viewing = null; _fullscreen = false; }) : null,
      onToggleDraw: canDraw ? () => setState(() => _drawMode = !_drawMode) : null,
      onFullscreen: widget.isTeacher ? () => setState(() => _fullscreen = !_fullscreen) : null,
      onZoomChanged: widget.isTeacher ? (z) {
        setState(() => _zoom = z);
        ref.read(classroomSessionProvider.notifier).syncTeacherView(
          ref.read(firebaseFirestoreProvider),
          widget.sessionId, tab: 1,
          docId: _viewing?.id, docZoom: z,
        );
      } : null,
      onScrollChanged: widget.isTeacher ? (s) {
        setState(() => _scroll = s);
        ref.read(classroomSessionProvider.notifier).syncTeacherView(
          ref.read(firebaseFirestoreProvider),
          widget.sessionId, tab: 1,
          docId: _viewing?.id, docScroll: s,
        );
      } : null,
    );

    // Học sinh: chỉ hiện viewer full, không có list
    if (!widget.isTeacher) {
      return Container(color: const Color(0xFF0d1526), child: viewer);
    }

    // Giáo viên: list + viewer
    if (_fullscreen) return Container(color: const Color(0xFF0d1526), child: viewer);
    if (land) {
      return Container(color: const Color(0xFF0d1526), child: Row(children: [
        Container(width: 200,
            decoration: const BoxDecoration(
                border: Border(right: BorderSide(color: Color(0xFF1e2d40)))),
            child: _buildList()),
        Expanded(child: viewer),
      ]));
    }
    return Container(color: const Color(0xFF0d1526), child: Column(children: [
      Expanded(flex: 58, child: viewer),
      Container(height: 1, color: const Color(0xFF1e2d40)),
      Expanded(flex: 42, child: _buildList()),
    ]));
  }

  Widget _buildList() => Column(children: [
    Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Color(0xFF1e2d40)))),
      child: Row(children: [
        const Icon(Icons.folder_outlined, color: Colors.white54, size: 14),
        const SizedBox(width: 5),
        const Expanded(child: Text('Học liệu',
            style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600))),
        if (widget.isTeacher) GestureDetector(
          onTap: _uploading ? null : _upload,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
                color: _uploading ? Colors.grey.shade800 : const Color(0xFF2563eb),
                borderRadius: BorderRadius.circular(7)),
            child: _uploading
                ? SizedBox(width: 48, child: Column(mainAxisSize: MainAxisSize.min, children: [
              LinearProgressIndicator(value: _pct, backgroundColor: Colors.white24,
                  color: Colors.white, minHeight: 3),
              const SizedBox(height: 2),
              Text('${(_pct * 100).round()}%',
                  style: const TextStyle(color: Colors.white60, fontSize: 8)),
            ]))
                : const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.add, color: Colors.white, size: 12),
              SizedBox(width: 3),
              Text('Thêm', style: TextStyle(color: Colors.white, fontSize: 10)),
            ]),
          ),
        ),
      ]),
    ),
    Expanded(child: StreamBuilder<QuerySnapshot>(
      stream: _stream,
      builder: (_, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Center(child: CircularProgressIndicator(
              color: Color(0xFF3b82f6), strokeWidth: 2));
        }
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.folder_open_outlined, color: Colors.white24, size: 30),
          const SizedBox(height: 6),
          const Text('Chưa có học liệu', style: TextStyle(color: Colors.white38, fontSize: 11)),
          if (widget.isTeacher) const Padding(padding: EdgeInsets.only(top: 3),
              child: Text('Bấm "Thêm" để tải lên',
                  style: TextStyle(color: Colors.white24, fontSize: 9))),
        ]));
        return ListView.builder(
          padding: const EdgeInsets.all(6),
          itemCount: docs.length,
          itemBuilder: (_, i) {
            final d     = docs[i].data() as Map<String, dynamic>;
            final name  = d['name']        as String? ?? 'Tài liệu';
            final ext   = (d['extension']  as String? ?? '').toLowerCase();
            final size  = d['size']        as int?    ?? 0;
            final url   = d['downloadUrl'] as String?;
            final spath = d['storagePath'] as String?;
            final b64   = d['base64']      as String?;
            final isActive = _viewing?.id == docs[i].id;
            return GestureDetector(
              onTap: () {
                setState(() {
                  _viewing = _DocItem(
                    id: docs[i].id, name: name, ext: ext, size: size,
                    downloadUrl: url,
                    bytes: b64 != null ? base64Decode(b64) : Uint8List(0),
                  );
                  _currentPage = 0; // reset trang khi đổi tài liệu
                });
                // GV: sync docId lên Firestore để HS follow
                if (widget.isTeacher) {
                  ref.read(classroomSessionProvider.notifier).syncTeacherView(
                    ref.read(firebaseFirestoreProvider),
                    widget.sessionId,
                    tab: 1, // tab Tài liệu
                    docId: docs[i].id,
                    docPage: 0,
                  );
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                margin: const EdgeInsets.only(bottom: 4),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: isActive
                        ? const Color(0xFF2563eb).withValues(alpha: 0.18)
                        : const Color(0xFF1e293b),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: isActive
                        ? const Color(0xFF3b82f6) : const Color(0xFF2d3f55))),
                child: Row(children: [
                  Container(width: 28, height: 28,
                      decoration: BoxDecoration(
                          color: _extColor(ext).withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(6)),
                      child: Icon(_extIcon(ext), color: _extColor(ext), size: 13)),
                  const SizedBox(width: 7),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: TextStyle(
                        color: isActive ? Colors.white : Colors.white70,
                        fontSize: 10, fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis, maxLines: 1),
                    Text(_sizeStr(size),
                        style: const TextStyle(color: Colors.white38, fontSize: 9)),
                  ])),
                  Icon(isActive ? Icons.play_circle : Icons.play_circle_outline,
                      color: isActive ? const Color(0xFF3b82f6) : Colors.white24, size: 14),
                  if (widget.isTeacher) ...[
                    const SizedBox(width: 3),
                    GestureDetector(
                        onTap: () => _delete(docs[i].reference, spath),
                        child: const Icon(Icons.delete_outline, color: Colors.white24, size: 14)),
                  ],
                ]),
              ),
            );
          },
        );
      },
    )),
  ]);
}

// ─────────────────────────────────────────────────────────────
// DocViewer
// ─────────────────────────────────────────────────────────────

class _DocViewer extends StatefulWidget {
  const _DocViewer({
    super.key,
    required this.item, required this.drawMode, required this.canDraw,
    required this.sessionId, required this.strokes,
    required this.onClose, required this.onToggleDraw,
    this.onFullscreen, this.isFullscreen = false,
    this.isTeacher = false, this.syncPage, this.onPageChanged,
    this.zoom = 1.0, this.onZoomChanged,
    this.syncScroll = 0.0, this.onScrollChanged,
  });
  final _DocItem? item;
  final bool drawMode, canDraw, isFullscreen, isTeacher;
  final int? syncPage;
  final double zoom;
  final double syncScroll;
  final ValueChanged<int>? onPageChanged;
  final ValueChanged<double>? onZoomChanged;
  final ValueChanged<double>? onScrollChanged;
  final String sessionId;
  final AsyncValue<List<WhiteboardStrokeEntity>> strokes;
  final VoidCallback? onClose;
  final VoidCallback? onToggleDraw;
  final VoidCallback? onFullscreen;
  @override
  State<_DocViewer> createState() => _DocViewerState();
}

class _DocViewerState extends State<_DocViewer> {
  int _page  = 0;
  int _total = 1;

  @override
  void didUpdateWidget(_DocViewer old) {
    super.didUpdateWidget(old);
    if (old.item?.id != widget.item?.id) setState(() { _page = 0; _total = 1; });
    // HS: follow trang GV đang xem
    if (!widget.isTeacher && widget.syncPage != null && widget.syncPage != _page) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.syncPage! < _total) {
          setState(() => _page = widget.syncPage!);
        }
      });
    }
  }

  void _prev() {
    if (_page > 0) {
      setState(() => _page--);
      widget.onPageChanged?.call(_page);
    }
  }
  void _next() {
    if (_page < _total - 1) {
      setState(() => _page++);
      widget.onPageChanged?.call(_page);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final isPaged = item != null && item.ext == 'pdf';
    return Column(children: [
      // Toolbar
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        color: const Color(0xFF080e1d),
        child: Row(children: [
          if (item != null) ...[
            Icon(_extIcon(item.ext), color: _extColor(item.ext), size: 13),
            const SizedBox(width: 5),
            Expanded(child: Text(item.name,
                style: const TextStyle(color: Colors.white60, fontSize: 11),
                overflow: TextOverflow.ellipsis)),
            if (isPaged) ...[
              _NavBtn(Icons.chevron_left, _page > 0 ? _prev : null),
              Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFF1e293b),
                      borderRadius: BorderRadius.circular(6)),
                  child: Text('${_page + 1} / $_total',
                      style: const TextStyle(color: Colors.white60, fontSize: 10))),
              _NavBtn(Icons.chevron_right, _page < _total - 1 ? _next : null),
              const SizedBox(width: 4),
            ],
            // Chỉ GV mới thấy nút vẽ, fullscreen, đóng
            if (widget.isTeacher) ...[
              if (widget.onToggleDraw != null)
                GestureDetector(
                  onTap: widget.onToggleDraw,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                    decoration: BoxDecoration(
                        color: widget.drawMode
                            ? const Color(0xFF2563eb).withValues(alpha: 0.3)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(color: widget.drawMode
                            ? const Color(0xFF3b82f6) : Colors.white12)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.draw_outlined, size: 13,
                          color: widget.drawMode ? const Color(0xFF3b82f6) : Colors.white38),
                      const SizedBox(width: 3),
                      Text(widget.drawMode ? 'Vẽ: ON' : 'Vẽ: OFF',
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700,
                              color: widget.drawMode ? const Color(0xFF3b82f6) : Colors.white38)),
                    ]),
                  ),
                ),
              const SizedBox(width: 6),
              if (widget.onFullscreen != null)
                _NavBtn(widget.isFullscreen ? Icons.fullscreen_exit : Icons.fullscreen, widget.onFullscreen),
              const SizedBox(width: 2),
              if (widget.onClose != null)
                _NavBtn(Icons.close, widget.onClose),
            ],
          ] else ...[
            const Icon(Icons.auto_stories_outlined, color: Colors.white24, size: 13),
            const SizedBox(width: 6),
            const Expanded(child: Text('Vùng chiếu học liệu',
                style: TextStyle(color: Colors.white24, fontSize: 11))),
          ],
        ]),
      ),
      // Content
      Expanded(child: Stack(children: [
        Positioned.fill(child: item == null ? _empty() : _content(item)),
        // Strokes vẽ lên tài liệu — cùng Transform.scale với nội dung
        // Khi zoom thay đổi, canvas scale đúng theo → tọa độ không lệch
        if (item != null)
          Positioned.fill(child: widget.strokes.when(
            data: (list) => Transform.scale(
              scale: widget.zoom,
              alignment: Alignment.topCenter,
              child: WhiteboardCanvas(
                sessionId: widget.sessionId,
                strokes: list,
                readonly: !widget.drawMode,
                transparent: true,
              ),
            ),
            loading: () => const SizedBox.shrink(),
            error:   (_, __) => const SizedBox.shrink(),
          )),
        // Viền xanh + mini toolbar khi đang vẽ
        if (widget.drawMode) ...[
          Positioned.fill(child: IgnorePointer(child: Container(
            decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFF3b82f6), width: 2)),
          ))),
          // Mini toolbar vẽ — góc trên trái, tránh toolbar header
          Positioned(
            top: 6, left: 6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xCC1e293b),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white12),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: WhiteboardToolbar(
                  sessionId: widget.sessionId,
                  isTeacher: widget.isTeacher,
                  studentCanDraw: true,
                ),
              ),
            ),
          ),
        ],
        // Zoom bar — chỉ GV, chỉ khi đang xem tài liệu
        if (widget.isTeacher && item != null && widget.onZoomChanged != null)
          Positioned(
            bottom: 10, right: 10,
            child: _ZoomBar(
              zoom: widget.zoom,
              onZoomIn:  widget.zoom < 3.0 ? () => widget.onZoomChanged!(
                  _nextZoom(widget.zoom, up: true)) : null,
              onZoomOut: widget.zoom > 0.5 ? () => widget.onZoomChanged!(
                  _nextZoom(widget.zoom, up: false)) : null,
              onReset:   widget.zoom != 1.0 ? () => widget.onZoomChanged!(1.0) : null,
            ),
          ),
      ])),
    ]);
  }

  static const _zoomSteps = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 2.5, 3.0];
  static double _nextZoom(double cur, {required bool up}) {
    if (up) return _zoomSteps.firstWhere((s) => s > cur + 0.01, orElse: () => 3.0);
    return _zoomSteps.lastWhere((s) => s < cur - 0.01, orElse: () => 0.5);
  }

  Widget _empty() {
    if (!widget.isTeacher) {
      return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.cast_outlined, color: Colors.white12, size: 48),
        const SizedBox(height: 10),
        const Text('Đang chờ giáo viên chiếu tài liệu...',
            style: TextStyle(color: Colors.white24, fontSize: 12)),
      ]));
    }
    return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.auto_stories_outlined, color: Colors.white12, size: 48),
      const SizedBox(height: 10),
      const Text('Chọn tài liệu bên dưới để chiếu',
          style: TextStyle(color: Colors.white24, fontSize: 12)),
      const SizedBox(height: 4),
      const Text('PDF • PNG • JPG • PPTX • DOCX',
          style: TextStyle(color: Colors.white12, fontSize: 10)),
    ]));
  }

  Widget _content(_DocItem item) {
    final ext = item.ext;
    final url = item.downloadUrl;

    // Không có URL thì không hiển thị được gì
    if (url == null || url.isEmpty) return _nodata();

    // DocViewerWidget hỗ trợ đa nền tảng:
    // - Web:    PDF dùng pdf.js canvas, PPTX dùng PptxViewJS, ảnh dùng Image.network
    // - Mobile: PDF + PPTX dùng InAppWebView với pdf.js/PptxViewJS inline HTML
    //           ảnh dùng InteractiveViewer + Image.network (có pinch-to-zoom)
    if (['pdf','pptx','png','jpg','jpeg'].contains(ext)) {
      return DocViewerWidget(
        key:             ValueKey('doc_${item.id}_$_page'),
        ext:             ext,
        downloadUrl:     url,
        page:            _page,
        zoom:            widget.zoom,
        isTeacher:       widget.isTeacher,
        lockScroll:      widget.drawMode, // khi vẽ: lock scroll WebView
        syncScroll:      widget.syncScroll,
        onScrollChanged: widget.onScrollChanged,
        onZoomChanged:   widget.onZoomChanged,
        onTotalPages:    (n) { if (mounted && _total != n) setState(() => _total = n); },
      );
    }

    // DOCX: web dùng Google Docs Viewer iframe, mobile hiện thông báo
    if (ext == 'docx') {
      if (kIsWeb) return buildOfficeEmbedWeb(item.id, url);
      return _OfficeInfoCard(item: item);
    }

    return _nodata();
  }

  Widget _nodata() => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.cloud_off_outlined, color: Colors.white24, size: 36),
    const SizedBox(height: 8),
    const Text('Không có dữ liệu', style: TextStyle(color: Colors.white38, fontSize: 11)),
  ]));
}

// ─────────────────────────────────────────────────────────────
// PDF.js viewer — renders từng trang vào <canvas>
// ─────────────────────────────────────────────────────────────


class _OfficeInfoCard extends StatelessWidget {
  const _OfficeInfoCard({required this.item});
  final _DocItem item;

  @override
  Widget build(BuildContext context) => Container(
      color: const Color(0xFF060d18),
      child: Center(child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: _extColor(item.ext).withValues(alpha: 0.1),
                    shape: BoxShape.circle),
                child: Icon(_extIcon(item.ext), color: _extColor(item.ext), size: 48)),
            const SizedBox(height: 14),
            Text(item.name, style: const TextStyle(color: Colors.white70, fontSize: 13),
                textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(_sizeStr(item.size),
                style: const TextStyle(color: Colors.white38, fontSize: 10)),
            const SizedBox(height: 20),

            // Hướng dẫn rõ ràng
            Container(padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                    color: const Color(0xFF1e293b),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF2d3f55))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Row(children: [
                    Icon(Icons.info_outline, color: Color(0xFF3b82f6), size: 16),
                    SizedBox(width: 8),
                    Text('Không thể xem trực tiếp trên web',
                        style: TextStyle(color: Colors.white70, fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ]),
                  const SizedBox(height: 10),
                  const Text(
                    'Để chiếu tài liệu này trong lớp:\n'
                        '• Mở file bằng PowerPoint/Word\n'
                        '• Xuất (Export) sang định dạng PDF\n'
                        '• Tải lại file PDF lên học liệu',
                    style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.6),
                  ),
                ])),
          ]))));
}

// ─────────────────────────────────────────────────────────────

class _NavBtn extends StatelessWidget {
  const _NavBtn(this.icon, this.onTap);
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
      onTap: onTap,
      child: Opacity(
          opacity: onTap == null ? 0.25 : 1.0,
          child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Icon(icon, color: Colors.white60, size: 18))));
}

class _DocItem {
  const _DocItem({
    required this.id, required this.name, required this.ext,
    required this.size, required this.bytes, this.downloadUrl,
  });
  final String id, name, ext;
  final int size;
  final Uint8List bytes;
  final String? downloadUrl;
}

String _sizeStr(int b) {
  if (b == 0) return '';
  if (b < 1024) return '$b B';
  if (b < 1048576) return '${(b/1024).toStringAsFixed(0)} KB';
  return '${(b/1048576).toStringAsFixed(1)} MB';
}

IconData _extIcon(String ext) {
  if (ext == 'pdf')                       return Icons.picture_as_pdf_outlined;
  if (['png','jpg','jpeg'].contains(ext)) return Icons.image_outlined;
  if (ext == 'pptx')                      return Icons.slideshow_outlined;
  if (ext == 'docx')                      return Icons.description_outlined;
  return Icons.insert_drive_file_outlined;
}

Color _extColor(String ext) {
  if (ext == 'pdf')                       return Colors.redAccent;
  if (['png','jpg','jpeg'].contains(ext)) return Colors.green;
  if (ext == 'pptx')                      return Colors.orange;
  if (ext == 'docx')                      return Colors.blue;
  return Colors.grey;
}

// ─────────────────────────────────────────────────────────────
// Zoom bar — chỉ hiện cho GV
// ─────────────────────────────────────────────────────────────

class _ZoomBar extends StatelessWidget {
  const _ZoomBar({
    required this.zoom,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onReset,
  });
  final double zoom;
  final VoidCallback? onZoomIn, onZoomOut, onReset;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
    decoration: BoxDecoration(
      color: const Color(0xCC1e293b),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Colors.white12),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      _ZBtn(icon: Icons.remove, onTap: onZoomOut),
      GestureDetector(
        onTap: onReset,
        child: Container(
          constraints: const BoxConstraints(minWidth: 44),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Text(
            '${(zoom * 100).round()}%',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: zoom != 1.0 ? const Color(0xFF60a5fa) : Colors.white60,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      _ZBtn(icon: Icons.add, onTap: onZoomIn),
    ]),
  );
}

class _ZBtn extends StatelessWidget {
  const _ZBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Opacity(
      opacity: onTap == null ? 0.3 : 1.0,
      child: Container(
        width: 28, height: 28,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.07),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 14, color: Colors.white70),
      ),
    ),
  );
}