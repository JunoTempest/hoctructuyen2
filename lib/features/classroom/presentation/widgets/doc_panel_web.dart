// lib/features/classroom/presentation/widgets/doc_panel_web.dart
// Web-only: JS interop, file picker via showOpenFilePicker, PDF.js viewer
// Chỉ compile trên Flutter Web — import qua conditional import trong doc_panel.dart

import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

// ── JS interop: pdf.js ────────────────────────────────────────
// QUAN TRỌNG: Hàm pdfRenderPage trong web/pdf_worker.js phải render canvas
// với scale tính theo containerWidth/page.getViewport(1).width để fill đủ,
// thay vì dùng scale cố định 1.5. Xem fix bên dưới trong index.html / pdf_worker.js
@JS('pdfLoad')
external JSPromise<JSNumber> _jsPdfLoad(JSString id, JSString url);
@JS('pdfRenderPage')
external JSPromise<JSBoolean> _jsPdfRenderPage(JSString id, JSNumber page, JSString canvasId);
@JS('pdfUnload')
external void _jsPdfUnload(JSString id);

// ── JS interop: showOpenFilePicker ───────────────────────────
extension type _FSHandle._(JSObject _) implements JSObject {
  external JSPromise<web.File> getFile();
}
@JS('window.showOpenFilePicker')
external JSPromise<JSArray<_FSHandle>> _jsPicker(JSObject opts);

// ── Upload: web dùng showOpenFilePicker ──────────────────────
Future<({Uint8List bytes, String name})?> pickDocFileWeb() async {
  try {
    final handles = await _jsPicker(
        {'multiple': false}.jsify() as JSObject).toDart;
    if (handles.length == 0) return null;
    final file = await handles[0].getFile().toDart;
    final buf  = await file.arrayBuffer().toDart;
    return (bytes: buf.toDart.asUint8List(), name: file.name);
  } catch (_) { return null; }
}

// ── Google Docs iframe embed ─────────────────────────────────
Widget buildOfficeEmbedWeb(String docId, String downloadUrl) {
  final gdocsUrl = Uri.encodeFull(
      'https://docs.google.com/viewer?url=$downloadUrl&embedded=true');
  final viewId = 'gdocs_$docId';
  // ignore: undefined_prefixed_name
  ui_web.platformViewRegistry.registerViewFactory(viewId, (_) {
    final iframe = web.HTMLIFrameElement()
      ..src   = gdocsUrl
      ..style.width  = '100%'
      ..style.height = '100%'
      ..style.border = 'none'
      ..style.background = '#060d18';
    return iframe;
  });
  return Container(
      color: const Color(0xFF060d18),
      child: HtmlElementView(viewType: viewId));
}

class DocPanelPdfViewer extends StatefulWidget {
  const DocPanelPdfViewer({
    super.key,
    this.url, this.bytes,
    required this.page,
    required this.onTotalPages,
  }) : assert(url != null || bytes != null);
  final String?     url;
  final Uint8List?  bytes;
  final int         page;
  final ValueChanged<int> onTotalPages;
  @override State<DocPanelPdfViewer> createState() => DocPanelPdfViewerState();
}

class DocPanelPdfViewerState extends State<DocPanelPdfViewer> {
  final String _docId    = 'pdfdoc_${DateTime.now().millisecondsSinceEpoch}';
  final String _canvasId = 'pdfcanvas_${DateTime.now().millisecondsSinceEpoch}';
  final String _viewId   = 'pdfview_${DateTime.now().millisecondsSinceEpoch}';

  bool   _loading = true;
  String? _error;
  int    _loadedPage = -1;
  String? _blobUrl;

  @override
  void initState() {
    super.initState();
    _registerView();
    _loadPdf();
  }

  void _registerView() {
    // ignore: undefined_prefixed_name
    ui_web.platformViewRegistry.registerViewFactory(_viewId, (_) {
      final div = web.HTMLDivElement()
        ..style.width      = '100%'
        ..style.height     = '100%'
        ..style.background = '#060d18'
        ..style.display    = 'flex'
        ..style.alignItems = 'center'
        ..style.justifyContent = 'center'
        ..style.overflow   = 'hidden';
      final canvas = web.HTMLCanvasElement()
        ..id     = _canvasId
        // Fit toàn bộ vùng xem, giữ tỉ lệ trang PDF
        ..style.width     = '100%'
        ..style.height    = '100%'
        ..style.objectFit = 'contain';
      div.appendChild(canvas);
      return div;
    });
  }

  Future<void> _loadPdf() async {
    try {
      String url = widget.url ?? '';
      if (widget.bytes != null && widget.url == null) {
        // Tạo blob URL từ bytes
        final blob = web.Blob([widget.bytes!.toJS].toJS,
            web.BlobPropertyBag(type: 'application/pdf'));
        url = web.URL.createObjectURL(blob);
        _blobUrl = url;
      }
      final total = await _jsPdfLoad(_docId.toJS, url.toJS).toDart;
      final n = total.toDartInt;
      if (n <= 0) throw 'Không đọc được PDF';
      widget.onTotalPages(n);
      if (mounted) setState(() => _loading = false);
      await _renderPage(widget.page);
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _renderPage(int page) async {
    if (_loading || _error != null) return;
    _loadedPage = page;
    await _jsPdfRenderPage(_docId.toJS, (page + 1).toJS, _canvasId.toJS).toDart;
  }

  @override
  void didUpdateWidget(DocPanelPdfViewer old) {
    super.didUpdateWidget(old);
    if (!_loading && _error == null && old.page != widget.page) {
      _renderPage(widget.page);
    }
  }

  @override
  void dispose() {
    _jsPdfUnload(_docId.toJS);
    if (_blobUrl != null) web.URL.revokeObjectURL(_blobUrl!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return Container(color: const Color(0xFF060d18),
        child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          const CircularProgressIndicator(color: Color(0xFF3b82f6), strokeWidth: 2),
          const SizedBox(height: 10),
          const Text('Đang tải PDF...', style: TextStyle(color: Colors.white38, fontSize: 11)),
        ])));
    if (_error != null) return Container(color: const Color(0xFF060d18),
        child: Center(child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text('Lỗi: $_error',
                style: const TextStyle(color: Colors.redAccent, fontSize: 11),
                textAlign: TextAlign.center))));

    // Trigger render sau khi view đã mount
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_loadedPage != widget.page) _renderPage(widget.page);
    });

    return Container(color: const Color(0xFF060d18),
        child: HtmlElementView(viewType: _viewId));
  }
}

// ─────────────────────────────────────────────────────────────
// Office info card — PPTX/DOCX không xem trực tiếp được
// ─────────────────────────────────────────────────────────────