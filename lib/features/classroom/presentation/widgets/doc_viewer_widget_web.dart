// lib/features/classroom/presentation/widgets/doc_viewer_widget_web.dart
// Web-only: PDF.js viewer + PPTX viewer
// Chỉ compile trên Flutter Web — được import qua conditional import

import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

// ── JS interop ────────────────────────────────────────────────
@JS('pdfLoad')
external JSPromise<JSNumber> _jsPdfLoad(JSString id, JSString url);
@JS('pdfRenderPage')
external JSPromise<JSBoolean> _jsPdfRenderPage(JSString id, JSNumber page, JSString canvasId);
@JS('pdfSetScale')
external void _jsPdfSetScale(JSString id, JSNumber scale);
@JS('pdfUnload')
external void _jsPdfUnload(JSString id);
@JS('pptxLoad')
external JSPromise<JSNumber> _jsPptxLoad(JSString id, JSArrayBuffer buf);
@JS('pptxGoTo')
external JSPromise<JSBoolean> _jsPptxGoTo(JSString id, JSNumber slideIndex);
@JS('pptxUnload')
external void _jsPptxUnload(JSString id);

class PdfJsViewerWeb extends StatefulWidget {
  const PdfJsViewerWeb({
    super.key, required this.url, required this.page,
    required this.scale, this.onTotalPages,
  });
  final String url;
  final int page;
  final double scale;
  final ValueChanged<int>? onTotalPages;
  @override State<PdfJsViewerWeb> createState() => _PdfJsViewerWebState();
}

class _PdfJsViewerWebState extends State<PdfJsViewerWeb> {
  late final String _docId;
  late final String _canvasId;
  late final String _viewId;
  bool _loading = true;
  String? _error;
  int _renderedPage = -1;
  double _renderedScale = -1;

  @override
  void initState() {
    super.initState();
    final ts = DateTime.now().millisecondsSinceEpoch;
    _docId    = 'pdfdoc_$ts';
    _canvasId = 'pdfcanvas_$ts';
    _viewId   = 'pdfview_$ts';
    _registerView();
    // Đợi canvas mount vào DOM
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 200), _load);
    });
  }

  void _registerView() {
    // ignore: undefined_prefixed_name
    ui_web.platformViewRegistry.registerViewFactory(_viewId, (_) {
      final div = web.HTMLDivElement()
        ..style.width          = '100%'
        ..style.height         = '100%'
        ..style.background     = '#060d18'
        ..style.display        = 'flex'
        ..style.alignItems     = 'center'
        ..style.justifyContent = 'center'
        ..style.overflow       = 'auto';
      final canvas = web.HTMLCanvasElement()..id = _canvasId;
      div.appendChild(canvas);
      return div;
    });
  }

  Future<void> _load() async {
    try {
      final total = await _jsPdfLoad(_docId.toJS, widget.url.toJS).toDart;
      final n = total.toDartInt;
      if (n <= 0) throw Exception('Không đọc được PDF');
      widget.onTotalPages?.call(n);
      if (mounted) setState(() => _loading = false);
      await _render(widget.page, widget.scale);
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _render(int page, double scale) async {
    _renderedPage  = page;
    _renderedScale = scale;
    _jsPdfSetScale(_docId.toJS, scale.toJS);
    await _jsPdfRenderPage(_docId.toJS, (page + 1).toJS, _canvasId.toJS).toDart;
  }

  @override
  void didUpdateWidget(PdfJsViewerWeb old) {
    super.didUpdateWidget(old);
    if (!_loading && _error == null &&
        (old.page != widget.page || old.scale != widget.scale)) {
      WidgetsBinding.instance.addPostFrameCallback((_) =>
          _render(widget.page, widget.scale));
    }
  }

  @override
  void dispose() { _jsPdfUnload(_docId.toJS); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (_loading) return _loader('Đang tải PDF...');
    if (_error != null) return _err(_error!);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_renderedPage != widget.page || _renderedScale != widget.scale) {
        _render(widget.page, widget.scale);
      }
    });
    return Container(color: const Color(0xFF060d18),
        child: HtmlElementView(viewType: _viewId));
  }
}

// ─────────────────────────────────────────────────────────────
// PPTX viewer — Web (PptxViewJS)
// ─────────────────────────────────────────────────────────────

class PptxViewerWeb extends StatefulWidget {
  const PptxViewerWeb({
    super.key, required this.downloadUrl, required this.page, this.onTotalSlides,
  });
  final String downloadUrl;
  final int page;
  final ValueChanged<int>? onTotalSlides;
  @override State<PptxViewerWeb> createState() => _PptxViewerWebState();
}

class _PptxViewerWebState extends State<PptxViewerWeb> {
  late final String _id;
  late final String _viewId;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final ts = DateTime.now().millisecondsSinceEpoch;
    _id     = 'pptx_$ts';
    _viewId = 'pptxview_$ts';
    _registerView();
    // Đợi HtmlElementView mount vào DOM trước khi gọi JS
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 600), _load);
    });
  }

  void _registerView() {
    final canvasId = 'pptx_canvas_$_id';
    // ignore: undefined_prefixed_name
    ui_web.platformViewRegistry.registerViewFactory(_viewId, (_) {
      final div = web.HTMLDivElement()
        ..style.width          = '100%'
        ..style.height         = '100%'
        ..style.background     = '#1a1a2e'
        ..style.display        = 'flex'
        ..style.alignItems     = 'center'
        ..style.justifyContent = 'center'
        ..style.overflow       = 'hidden';
      final canvas = web.HTMLCanvasElement()
        ..id              = canvasId
        ..style.maxWidth  = '100%'
        ..style.maxHeight = '100%';
      div.appendChild(canvas);
      return div;
    });
  }

  Future<void> _load() async {
    try {
      final resp = await web.window.fetch(widget.downloadUrl.toJS).toDart;
      final buf  = await resp.arrayBuffer().toDart;
      final total = await _jsPptxLoad(_id.toJS, buf).toDart;
      final n = total.toDartInt;
      if (n < 0) throw Exception('Không đọc được PPTX');
      widget.onTotalSlides?.call(n);
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  @override
  void didUpdateWidget(PptxViewerWeb old) {
    super.didUpdateWidget(old);
    if (!_loading && _error == null && old.page != widget.page) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await _jsPptxGoTo(_id.toJS, widget.page.toJS).toDart;
      });
    }
  }

  @override
  void dispose() { _jsPptxUnload(_id.toJS); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (_loading) return _loader('Đang tải PPTX...');
    if (_error != null) return _err(_error!);
    return Container(color: const Color(0xFF1a1a2e),
        child: HtmlElementView(viewType: _viewId));
  }
}

// ─────────────────────────────────────────────────────────────
// InAppWebView viewer — Android + iOS
// Dùng HTML inline với pdf.js / PptxViewJS chạy trong WebView thật
// ─────────────────────────────────────────────────────────────

Widget _loader(String msg) {
  return Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 12),
        Text(msg, style: const TextStyle(color: Colors.white)),
      ],
    ),
  );
}

Widget _err(String msg) {
  return Center(
    child: Text(
      msg,
      style: const TextStyle(color: Colors.red),
      textAlign: TextAlign.center,
    ),
  );
}