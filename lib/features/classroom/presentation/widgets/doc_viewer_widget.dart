// lib/features/classroom/presentation/widgets/doc_viewer_widget.dart

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'doc_viewer_widget_web.dart'
if (dart.library.io) 'doc_viewer_widget_stub.dart';

// ─────────────────────────────────────────────────────────────
// DocViewerWidget
// - GV: pinch/scroll → onZoomChanged callback → sync Firestore
// - HS: nhận zoom từ ngoài (syncDocZoom) → apply vào viewer
// ─────────────────────────────────────────────────────────────

class DocViewerWidget extends StatelessWidget {
  const DocViewerWidget({
    super.key,
    required this.ext,
    required this.downloadUrl,
    this.page = 0,
    this.zoom = 1.0,
    this.syncScroll = 0.0,
    this.lockScroll = false,
    this.isTeacher = false,
    this.onTotalPages,
    this.onZoomChanged,
    this.onScrollChanged,
  });
  final String ext;
  final String downloadUrl;
  final int page;
  final double zoom;
  final double syncScroll;
  final bool lockScroll;
  final bool isTeacher;
  final ValueChanged<int>? onTotalPages;
  final ValueChanged<double>? onZoomChanged;
  final ValueChanged<double>? onScrollChanged; // chỉ GV dùng

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      if (ext == 'pdf') {
        return PdfJsViewerWeb(
          key: ValueKey('pdf_$downloadUrl'),
          url: downloadUrl,
          page: page,
          scale: zoom,
          onTotalPages: onTotalPages,
        );
      }
      if (ext == 'pptx') {
        return PptxViewerWeb(
          key: ValueKey('pptx_$downloadUrl'),
          downloadUrl: downloadUrl,
          page: page,
          onTotalSlides: onTotalPages,
        );
      }
      if (['png', 'jpg', 'jpeg'].contains(ext)) {
        return _ImageViewer(url: downloadUrl, zoom: zoom,
            isTeacher: isTeacher, onZoomChanged: onZoomChanged);
      }
      return _unsupported(ext);
    }

    // Mobile — ưu tiên
    if (['png', 'jpg', 'jpeg'].contains(ext)) {
      return _ImageViewer(url: downloadUrl, zoom: zoom,
          isTeacher: isTeacher, onZoomChanged: onZoomChanged);
    }
    return _InAppDocViewer(
      key: ValueKey('inapp_${downloadUrl}_$page'),
      ext: ext,
      downloadUrl: downloadUrl,
      page: page,
      scale: zoom,
      syncScroll: syncScroll,
      lockScroll: lockScroll,
      isTeacher: isTeacher,
      onTotalPages: onTotalPages,
      onZoomChanged: onZoomChanged,
      onScrollChanged: onScrollChanged,
    );
  }

  Widget _unsupported(String ext) => Center(child: Column(
    mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.insert_drive_file_outlined, color: Colors.white24, size: 40),
    const SizedBox(height: 8),
    Text('Định dạng .$ext chưa hỗ trợ xem trực tiếp',
        style: const TextStyle(color: Colors.white38, fontSize: 11)),
  ],
  ));
}

// ─────────────────────────────────────────────────────────────
// Ảnh — pinch mobile, scroll web
// ─────────────────────────────────────────────────────────────

class _ImageViewer extends StatefulWidget {
  const _ImageViewer({required this.url, required this.zoom,
    required this.isTeacher, this.onZoomChanged});
  final String url;
  final double zoom;
  final bool isTeacher;
  final ValueChanged<double>? onZoomChanged;
  @override
  State<_ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<_ImageViewer> {
  final _transformCtrl = TransformationController();

  @override
  void didUpdateWidget(_ImageViewer old) {
    super.didUpdateWidget(old);
    // HS: apply zoom từ GV
    if (!widget.isTeacher && old.zoom != widget.zoom) {
      _transformCtrl.value = Matrix4.identity()..scale(widget.zoom);
    }
  }

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    color: const Color(0xFF060d18),
    child: InteractiveViewer(
      transformationController: _transformCtrl,
      minScale: 0.25,
      maxScale: 5.0,
      onInteractionEnd: widget.isTeacher ? (details) {
        // Lấy scale hiện tại từ matrix và report lên GV
        final scale = _transformCtrl.value.getMaxScaleOnAxis();
        widget.onZoomChanged?.call(scale);
      } : null,
      child: Center(child: Image.network(
        widget.url, fit: BoxFit.contain,
        loadingBuilder: (_, child, prog) => prog == null ? child :
        Center(child: CircularProgressIndicator(
            value: prog.expectedTotalBytes != null
                ? prog.cumulativeBytesLoaded / prog.expectedTotalBytes! : null,
            color: const Color(0xFF3b82f6))),
        errorBuilder: (_, __, ___) =>
        const Text('Lỗi tải ảnh', style: TextStyle(color: Colors.white38)),
      )),
    ),
  );
}

// ─────────────────────────────────────────────────────────────
// InAppWebView — Android + iOS (MOBILE FIRST)
// GV: wheel/pinch → JS → callHandler('onZoom') → Dart → Firestore
// HS: nhận scale từ bên ngoài → window.setZoom()
// ─────────────────────────────────────────────────────────────

class _InAppDocViewer extends StatefulWidget {
  const _InAppDocViewer({
    super.key,
    required this.ext,
    required this.downloadUrl,
    required this.page,
    required this.scale,
    required this.isTeacher,
    this.syncScroll = 0.0,
    this.lockScroll = false,
    this.onTotalPages,
    this.onZoomChanged,
    this.onScrollChanged,
  });
  final String ext, downloadUrl;
  final int page;
  final double scale;
  final double syncScroll;
  final bool lockScroll;
  final bool isTeacher;
  final ValueChanged<int>? onTotalPages;
  final ValueChanged<double>? onZoomChanged;
  final ValueChanged<double>? onScrollChanged;
  @override
  State<_InAppDocViewer> createState() => _InAppDocViewerState();
}

class _InAppDocViewerState extends State<_InAppDocViewer> {
  InAppWebViewController? _ctrl;
  bool _loading = true;

  String get _html {
    final url      = widget.downloadUrl;
    final page     = widget.page + 1;
    final scale    = widget.scale;
    // GV: JS báo zoom về Flutter. HS: chỉ nhận lệnh, không báo ngược
    final zoomReport = widget.isTeacher
        ? "window.flutter_inappwebview?.callHandler('onZoom', curScale);"
        : '';

    if (widget.ext == 'pdf') {
      return '''<!DOCTYPE html><html><head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1,user-scalable=yes">
<style>
  * { margin:0; padding:0; box-sizing:border-box; }
  body { background:#060d18; display:flex; align-items:flex-start;
         justify-content:center; min-height:100vh; overflow:auto; }
  #wrap { transform-origin: top center; }
  canvas { display:block; }
  #msg { color:#aaa; font-family:sans-serif; font-size:14px;
         position:fixed; top:50%; left:50%; transform:translate(-50%,-50%); }
</style>
</head><body>
<div id="msg">Đang tải PDF...</div>
<div id="wrap"><canvas id="c"></canvas></div>
<script type="module">
  import * as pdfjsLib from 'https://cdnjs.cloudflare.com/ajax/libs/pdf.js/4.0.379/pdf.min.mjs';
  pdfjsLib.GlobalWorkerOptions.workerSrc =
    'https://cdnjs.cloudflare.com/ajax/libs/pdf.js/4.0.379/pdf.worker.min.mjs';
  let pdfDoc = null;
  let curPage = $page;
  let curScale = $scale;

  async function render(pageNum, sc) {
    const page = await pdfDoc.getPage(pageNum);
    const dpr  = window.devicePixelRatio || 1;
    const vp0  = page.getViewport({ scale: 1 });
    const fit  = window.innerWidth / vp0.width;
    const vp   = page.getViewport({ scale: fit * dpr });
    const c    = document.getElementById('c');
    c.width  = vp.width;
    c.height = vp.height;
    c.style.width  = (vp.width  / dpr) + 'px';
    c.style.height = (vp.height / dpr) + 'px';
    await page.render({ canvasContext: c.getContext('2d'), viewport: vp }).promise;
    document.getElementById('wrap').style.transform = 'scale(' + sc + ')';
    document.getElementById('msg').style.display = 'none';
  }

  // Lệnh từ Flutter
  window.setZoom   = sc => { curScale = sc; document.getElementById('wrap').style.transform = 'scale('+sc+')'; };
  window.goToPage  = p  => { curPage = p; render(curPage, curScale); };
  window.setScroll = y  => { window.scrollTo({ top: y, behavior: 'instant' }); };

  // Pinch/scroll của GV → báo về Flutter
  let pinchStartDist = 0;
  let pinchStartScale = curScale;
  document.addEventListener('touchstart', e => {
    if (e.touches.length === 2) {
      const dx = e.touches[0].clientX - e.touches[1].clientX;
      const dy = e.touches[0].clientY - e.touches[1].clientY;
      pinchStartDist  = Math.hypot(dx, dy);
      pinchStartScale = curScale;
    }
  }, { passive: true });
  document.addEventListener('touchmove', e => {
    if (e.touches.length === 2 && pinchStartDist > 0) {
      const dx   = e.touches[0].clientX - e.touches[1].clientX;
      const dy   = e.touches[0].clientY - e.touches[1].clientY;
      const dist = Math.hypot(dx, dy);
      curScale = Math.max(0.25, Math.min(5, pinchStartScale * (dist / pinchStartDist)));
      document.getElementById('wrap').style.transform = 'scale(' + curScale + ')';
    }
  }, { passive: true });
  document.addEventListener('touchend', e => {
    if (pinchStartDist > 0) {
      pinchStartDist = 0;
      $zoomReport
    }
  }, { passive: true });
  document.addEventListener('wheel', e => {
    if (e.ctrlKey) {
      e.preventDefault();
      curScale = Math.max(0.25, Math.min(5, curScale * (e.deltaY < 0 ? 1.1 : 0.9)));
      document.getElementById('wrap').style.transform = 'scale(' + curScale + ')';
      $zoomReport
    }
  }, { passive: false });

  // GV scroll → báo scrollY về Flutter (throttle 150ms)
  ${widget.isTeacher ? '''
  let scrollTimer = null;
  window.addEventListener('scroll', () => {
    if (scrollTimer) clearTimeout(scrollTimer);
    scrollTimer = setTimeout(() => {
      window.flutter_inappwebview?.callHandler('onScroll', window.scrollY);
    }, 150);
  }, { passive: true });
  ''' : ''}

  (async () => {
    try {
      pdfDoc = await pdfjsLib.getDocument('$url').promise;
      window.flutter_inappwebview?.callHandler('onTotal', pdfDoc.numPages);
      await render(curPage, curScale);
    } catch(e) { document.getElementById('msg').textContent = 'Lỗi: ' + e; }
  })();
</script>
</body></html>''';
    }

    if (widget.ext == 'pptx') {
      return '''<!DOCTYPE html><html><head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width,initial-scale=1,user-scalable=yes">
<script src="https://cdn.jsdelivr.net/npm/[email protected]/dist/jszip.min.js"></script>
<script src="https://cdn.jsdelivr.net/npm/[email protected]/dist/chart.umd.min.js"></script>
<script src="https://cdn.jsdelivr.net/npm/pptxviewjs/dist/PptxViewJS.min.js"></script>
<style>
  * { margin:0; padding:0; box-sizing:border-box; }
  body { background:#1a1a2e; display:flex; align-items:center;
         justify-content:center; min-height:100vh; overflow:auto; }
  #wrap { transform-origin: top center; transform: scale($scale); }
  #msg  { color:#aaa; font-family:sans-serif; font-size:14px; }
</style>
</head><body>
<div id="msg">Đang tải PPTX...</div>
<div id="wrap"><canvas id="c" width="1280" height="720"></canvas></div>
<script>
  let viewer = null;
  let curScale = $scale;

  window.setZoom   = sc => { curScale = sc; document.getElementById('wrap').style.transform = 'scale('+sc+')'; };
  window.goToPage  = p  => { if (viewer) viewer.renderSlide(p, document.getElementById('c')); };
  window.setScroll = y  => { window.scrollTo({ top: y, behavior: 'instant' }); };

  let pinchStartDist = 0;
  let pinchStartScale = curScale;
  document.addEventListener('touchstart', e => {
    if (e.touches.length === 2) {
      const dx = e.touches[0].clientX - e.touches[1].clientX;
      const dy = e.touches[0].clientY - e.touches[1].clientY;
      pinchStartDist  = Math.hypot(dx, dy);
      pinchStartScale = curScale;
    }
  }, { passive: true });
  document.addEventListener('touchmove', e => {
    if (e.touches.length === 2 && pinchStartDist > 0) {
      const dx   = e.touches[0].clientX - e.touches[1].clientX;
      const dy   = e.touches[0].clientY - e.touches[1].clientY;
      const dist = Math.hypot(dx, dy);
      curScale = Math.max(0.25, Math.min(5, pinchStartScale * (dist / pinchStartDist)));
      document.getElementById('wrap').style.transform = 'scale(' + curScale + ')';
    }
  }, { passive: true });
  document.addEventListener('touchend', () => {
    if (pinchStartDist > 0) { pinchStartDist = 0; $zoomReport }
  }, { passive: true });
  document.addEventListener('wheel', e => {
    if (e.ctrlKey) {
      e.preventDefault();
      curScale = Math.max(0.25, Math.min(5, curScale * (e.deltaY < 0 ? 1.1 : 0.9)));
      document.getElementById('wrap').style.transform = 'scale(' + curScale + ')';
      $zoomReport
    }
  }, { passive: false });

  ${widget.isTeacher ? '''
  let scrollTimer = null;
  window.addEventListener('scroll', () => {
    if (scrollTimer) clearTimeout(scrollTimer);
    scrollTimer = setTimeout(() => {
      window.flutter_inappwebview?.callHandler('onScroll', window.scrollY);
    }, 150);
  }, { passive: true });
  ''' : ''}

  (async () => {
    try {
      const buf = await (await fetch('$url')).arrayBuffer();
      viewer = new PptxViewJS.PPTXViewer({ canvas: document.getElementById('c') });
      await viewer.loadFile(buf);
      await viewer.renderSlide(${widget.page}, document.getElementById('c'));
      document.getElementById('msg').style.display = 'none';
      window.flutter_inappwebview?.callHandler('onTotal', viewer.slideCount || 1);
    } catch(e) { document.getElementById('msg').textContent = 'Lỗi: ' + e; }
  })();
</script>
</body></html>''';
    }

    return '<html><body><p style="color:white">Không hỗ trợ .${widget.ext}</p></body></html>';
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
    InAppWebView(
      initialData: InAppWebViewInitialData(data: _html),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        supportZoom: true,
        builtInZoomControls: true,
        displayZoomControls: false,
        transparentBackground: false,
      ),
      onWebViewCreated: (ctrl) {
        _ctrl = ctrl;
        ctrl.addJavaScriptHandler(
          handlerName: 'onTotal',
          callback: (args) => widget.onTotalPages?.call(
              args.isNotEmpty ? (args[0] as num).toInt() : 1),
        );
        if (widget.isTeacher) {
          ctrl.addJavaScriptHandler(
            handlerName: 'onZoom',
            callback: (args) {
              if (args.isNotEmpty) widget.onZoomChanged?.call((args[0] as num).toDouble());
            },
          );
          ctrl.addJavaScriptHandler(
            handlerName: 'onScroll',
            callback: (args) {
              if (args.isNotEmpty) widget.onScrollChanged?.call((args[0] as num).toDouble());
            },
          );
        }
      },
      onLoadStop: (_, __) {
        if (mounted) setState(() => _loading = false);
      },
    ),
    if (_loading) Positioned.fill(child: Container(
      color: const Color(0xFF060d18),
      child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        const CircularProgressIndicator(color: Color(0xFF3b82f6), strokeWidth: 2),
        const SizedBox(height: 10),
        Text('Đang tải ${widget.ext.toUpperCase()}...',
            style: const TextStyle(color: Colors.white38, fontSize: 11)),
      ])),
    )),
  ]);

  @override
  void didUpdateWidget(_InAppDocViewer old) {
    super.didUpdateWidget(old);
    if (old.scale != widget.scale && !widget.isTeacher) {
      _ctrl?.evaluateJavascript(source: 'window.setZoom(${widget.scale})');
    }
    if (old.page != widget.page) {
      _ctrl?.evaluateJavascript(source: 'window.goToPage(${widget.page + 1})');
    }
    if (!widget.isTeacher && old.syncScroll != widget.syncScroll) {
      _ctrl?.evaluateJavascript(source: 'window.setScroll(${widget.syncScroll})');
    }
    // Lock/unlock scroll khi bật/tắt vẽ
    if (old.lockScroll != widget.lockScroll) {
      final overflow = widget.lockScroll ? 'hidden' : 'auto';
      _ctrl?.evaluateJavascript(
          source: "document.body.style.overflow='$overflow'; document.documentElement.style.overflow='$overflow';");
    }
  }
}