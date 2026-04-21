// lib/features/classroom/presentation/widgets/whiteboard_canvas.dart

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/whiteboard_stroke_entity.dart';
import '../providers/whiteboard_provider.dart';

class WhiteboardCanvas extends ConsumerStatefulWidget {
  const WhiteboardCanvas({
    super.key,
    required this.sessionId,
    required this.strokes,
    this.transparent = false,
    this.readonly = false,
  });
  final String sessionId;
  final List<WhiteboardStrokeEntity> strokes;
  final bool readonly;
  final bool transparent;

  @override
  ConsumerState<WhiteboardCanvas> createState() => _WhiteboardCanvasState();
}

class _WhiteboardCanvasState extends ConsumerState<WhiteboardCanvas> {
  final List<Offset> _pts = [];
  bool _drawing = false;

  // Tọa độ pixel tuyệt đối — KHÔNG normalize
  Offset _local(PointerEvent e) {
    final box = context.findRenderObject() as RenderBox?;
    return box?.globalToLocal(e.position) ?? e.localPosition;
  }

  void _down(PointerEvent e) {
    if (e.kind == PointerDeviceKind.mouse && e.buttons != kPrimaryMouseButton) return;
    final pt = _local(e);
    final tool = ref.read(whiteboardViewModelProvider).tool;
    if (tool == WhiteboardTool.text) { _showTextInput(pt); return; }
    _drawing = true;
    ref.read(whiteboardViewModelProvider.notifier).onPanStart(pt);
    setState(() { _pts.clear(); _pts.add(pt); });
  }

  void _showTextInput(Offset position) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1e293b),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Nhập chữ', style: TextStyle(color: Colors.white, fontSize: 14)),
        content: TextField(
          controller: ctrl, autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: 'Nhập nội dung...',
            hintStyle: TextStyle(color: Colors.white38),
            enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF3b82f6))),
            focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFF3b82f6))),
          ),
          onSubmitted: (v) {
            Navigator.pop(context);
            if (v.trim().isNotEmpty) ref.read(whiteboardViewModelProvider.notifier)
                .addText(widget.sessionId, position, v.trim());
          },
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context),
              child: const Text('Huỷ', style: TextStyle(color: Colors.white54))),
          TextButton(
            onPressed: () {
              final v = ctrl.text.trim(); Navigator.pop(context);
              if (v.isNotEmpty) ref.read(whiteboardViewModelProvider.notifier)
                  .addText(widget.sessionId, position, v);
            },
            child: const Text('Thêm', style: TextStyle(color: Color(0xFF3b82f6))),
          ),
        ],
      ),
    );
  }

  void _move(PointerEvent e) {
    if (!_drawing) return;
    final pt = _local(e);
    final tool = ref.read(whiteboardViewModelProvider).tool;
    if (tool.isShape) {
      ref.read(whiteboardViewModelProvider.notifier).onPanUpdate(pt);
      setState(() { if (_pts.length > 1) _pts.removeLast(); _pts.add(pt); });
    } else {
      if (_pts.isNotEmpty) {
        final last = _pts.last;
        final dx = pt.dx - last.dx; final dy = pt.dy - last.dy;
        if (dx * dx + dy * dy < 4.0) return;
      }
      ref.read(whiteboardViewModelProvider.notifier).onPanUpdate(pt);
      setState(() => _pts.add(pt));
    }
  }

  void _up(PointerEvent e) {
    if (!_drawing) return;
    _drawing = false;
    ref.read(whiteboardViewModelProvider.notifier).onPanEnd(widget.sessionId);
    setState(() => _pts.clear());
  }

  @override
  Widget build(BuildContext context) {
    final vm = ref.watch(whiteboardViewModelProvider);
    final strokeColor = switch (vm.tool) {
      WhiteboardTool.eraser      => Colors.white,
      WhiteboardTool.highlighter => vm.color.withOpacity(0.4),
      _                          => vm.color,
    };
    final strokeWidth = switch (vm.tool) {
      WhiteboardTool.eraser      => vm.strokeWidth * 5,
      WhiteboardTool.highlighter => vm.strokeWidth * 3,
      _                          => vm.strokeWidth,
    };

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () =>
            ref.read(whiteboardViewModelProvider.notifier).undo(widget.sessionId),
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): () =>
            ref.read(whiteboardViewModelProvider.notifier).undo(widget.sessionId),
      },
      child: Focus(
        autofocus: false,
        child: MouseRegion(
          cursor: SystemMouseCursors.precise,
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown:   widget.readonly ? null : _down,
            onPointerMove:   widget.readonly ? null : _move,
            onPointerUp:     widget.readonly ? null : _up,
            onPointerCancel: widget.readonly ? null : _up,
            child: CustomPaint(
              painter: _BoardPainter(
                strokes:       widget.strokes,
                previewPoints: _pts,
                previewColor:  strokeColor,
                previewWidth:  strokeWidth,
                previewTool:   vm.tool,
                transparent:   widget.transparent,
              ),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Painter ───────────────────────────────────────────────────

class _BoardPainter extends CustomPainter {
  const _BoardPainter({
    required this.strokes,
    required this.previewPoints,
    required this.previewColor,
    required this.previewWidth,
    required this.previewTool,
    this.transparent = false,
  });

  final List<WhiteboardStrokeEntity> strokes;
  final List<Offset> previewPoints;
  final Color previewColor;
  final double previewWidth;
  final WhiteboardTool previewTool;
  final bool transparent;

  @override
  void paint(Canvas canvas, Size size) {
    if (!transparent) canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);

    for (final s in strokes) {
      final col = s.tool == WhiteboardTool.eraser ? Colors.white : s.color;
      if (s.tool == WhiteboardTool.text) {
        _drawText(canvas, s);
      } else if (s.tool.isShape) {
        if (s.points.length >= 2)
          _drawShape(canvas, s.tool, s.points.first, s.points.last, col, s.strokeWidth);
      } else {
        _drawFree(canvas, s.points, col, s.strokeWidth);
      }
    }

    if (previewPoints.length >= 2) {
      if (previewTool.isShape) {
        _drawShape(canvas, previewTool, previewPoints.first, previewPoints.last,
            previewColor, previewWidth);
      } else {
        _drawFree(canvas, previewPoints, previewColor, previewWidth);
      }
    }
  }

  Paint _paint(Color color, double width) => Paint()
    ..color       = color
    ..strokeWidth = width
    ..strokeCap   = StrokeCap.round
    ..strokeJoin  = StrokeJoin.round
    ..style       = PaintingStyle.stroke;

  void _drawText(Canvas canvas, WhiteboardStrokeEntity s) {
    if (s.points.isEmpty || (s.textContent ?? '').isEmpty) return;
    final pos   = s.points.first;
    final fSize = (s.strokeWidth * 5).clamp(12.0, 60.0);
    final tp = TextPainter(
      text: TextSpan(
        text: s.textContent,
        style: TextStyle(color: s.color, fontSize: fSize, fontWeight: FontWeight.w500),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 400);
    tp.paint(canvas, pos);
  }

  void _drawFree(Canvas canvas, List<Offset> pts, Color color, double width) {
    if (pts.length < 2) return;
    final paint = _paint(color, width);
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    if (pts.length == 2) {
      path.lineTo(pts[1].dx, pts[1].dy);
    } else {
      for (var i = 1; i < pts.length - 1; i++) {
        final mid = Offset((pts[i].dx + pts[i+1].dx)/2, (pts[i].dy + pts[i+1].dy)/2);
        path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
      }
      path.lineTo(pts.last.dx, pts.last.dy);
    }
    canvas.drawPath(path, paint);
  }

  void _drawShape(Canvas canvas, WhiteboardTool tool,
      Offset start, Offset end, Color color, double width) {
    final paint = _paint(color, width);
    final rect  = Rect.fromPoints(start, end);
    switch (tool) {
      case WhiteboardTool.line:
        canvas.drawLine(start, end, paint);
      case WhiteboardTool.rectangle:
        canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)), paint);
      case WhiteboardTool.circle:
        canvas.drawOval(rect, paint);
      case WhiteboardTool.triangle:
        final path = Path()
          ..moveTo(rect.center.dx, rect.top)
          ..lineTo(rect.right, rect.bottom)
          ..lineTo(rect.left, rect.bottom)
          ..close();
        canvas.drawPath(path, paint);
      case WhiteboardTool.trapezoid:
        final w = rect.width;
        final path = Path()
          ..moveTo(rect.left + w * 0.2, rect.top)
          ..lineTo(rect.right - w * 0.2, rect.top)
          ..lineTo(rect.right, rect.bottom)
          ..lineTo(rect.left, rect.bottom)
          ..close();
        canvas.drawPath(path, paint);
      default:
        break;
    }
  }

  @override
  bool shouldRepaint(_BoardPainter old) =>
      old.strokes != strokes ||
          old.previewPoints.length != previewPoints.length ||
          old.previewColor != previewColor ||
          old.previewTool != previewTool;
}