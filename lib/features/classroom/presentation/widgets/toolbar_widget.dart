// lib/features/classroom/presentation/widgets/toolbar_widget.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/entities/whiteboard_stroke_entity.dart';
import '../providers/whiteboard_provider.dart';

class WhiteboardToolbar extends ConsumerWidget {
  const WhiteboardToolbar({
    super.key,
    required this.sessionId,
    required this.isTeacher,
    this.studentCanDraw   = false,
    this.onToggleStudentDraw,
  });
  final String sessionId;
  final bool isTeacher, studentCanDraw;
  final VoidCallback? onToggleStudentDraw;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vm       = ref.watch(whiteboardViewModelProvider);
    final notifier = ref.read(whiteboardViewModelProvider.notifier);
    final canUndo  = notifier.canUndo;

    const drawTools = [
      WhiteboardTool.pen,
      WhiteboardTool.highlighter,
      WhiteboardTool.eraser,
      WhiteboardTool.laser,
      WhiteboardTool.text,
    ];

    final toolbar = Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFF1e293b),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [

        // ── Công cụ vẽ ────────────────────────────
        ...drawTools.map((tool) => _ToolBtn(
          icon: tool.icon, label: tool.label,
          isSelected: vm.tool == tool,
          onTap: () => notifier.setTool(tool),
        )),

        _Sep(),

        // ── Shapes ────────────────────────────────
        _ShapePickerBtn(current: vm.tool, onSelect: notifier.setTool),

        _Sep(),

        // ── Stroke width ──────────────────────────
        _StrokeBtn(current: vm.strokeWidth, onChange: notifier.setStrokeWidth),

        _Sep(),

        // ── Color picker ──────────────────────────
        if (vm.tool != WhiteboardTool.eraser)
          _ColorPickerBtn(current: vm.color, onSelect: notifier.setColor),

        _Sep(),

        // ── Undo ──────────────────────────────────
        Tooltip(
          message: 'Hoàn tác (Ctrl+Z)',
          child: GestureDetector(
            onTap: canUndo ? () => notifier.undo(sessionId) : null,
            child: AnimatedOpacity(
              opacity: canUndo ? 1.0 : 0.3,
              duration: const Duration(milliseconds: 150),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 1),
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(7)),
                child: const Icon(Icons.undo, size: 15, color: Colors.white70),
              ),
            ),
          ),
        ),

        // ── Student permission ────────────────────
        if (isTeacher && onToggleStudentDraw != null) ...[ _Sep(),
          _PermBtn(studentCanDraw: studentCanDraw, onTap: onToggleStudentDraw!),
        ],

        // ── Clear ─────────────────────────────────
        if (isTeacher) ...[ _Sep(),
          _ToolBtn(
            icon: Icons.delete_sweep_outlined, label: 'Xoá hết',
            isSelected: false, danger: true,
            onTap: () => _confirmClear(context, ref),
          ),
        ],
      ]),
    );

    // Keyboard shortcuts chỉ trên web/desktop
    if (kIsWeb) {
      return CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () =>
              notifier.undo(sessionId),
          const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): () =>
              notifier.undo(sessionId),
          const SingleActivator(LogicalKeyboardKey.delete): () =>
              notifier.undo(sessionId),
        },
        child: Focus(autofocus: false, child: toolbar),
      );
    }
    return toolbar;
  }

  void _confirmClear(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1e293b),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Xoá bảng?',
            style: TextStyle(color: Colors.white, fontSize: 15)),
        content: const Text('Toàn bộ nét vẽ sẽ bị xoá.',
            style: TextStyle(color: Colors.white60, fontSize: 13)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context),
              child: const Text('Huỷ', style: TextStyle(color: Color(0xFF94a3b8)))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            onPressed: () {
              Navigator.pop(context);
              ref.read(whiteboardViewModelProvider.notifier).clearBoard(sessionId);
            },
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
  }
}

// ── Color Picker ──────────────────────────────────────────────

class _ColorPickerBtn extends StatelessWidget {
  const _ColorPickerBtn({required this.current, required this.onSelect});
  final Color current;
  final ValueChanged<Color> onSelect;

  @override
  Widget build(BuildContext context) => PopupMenuButton<Color>(
    tooltip: 'Chọn màu',
    padding: EdgeInsets.zero,
    color: const Color(0xFF1e293b),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    offset: const Offset(0, -190),
    child: Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Colors.white24, width: 1.5),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 13, height: 13,
            decoration: BoxDecoration(color: current, shape: BoxShape.circle,
                border: Border.all(color: Colors.white38, width: 1))),
        const SizedBox(width: 3),
        const Icon(Icons.arrow_drop_up, color: Colors.white54, size: 14),
      ]),
    ),
    itemBuilder: (_) => [
      PopupMenuItem(
        enabled: false,
        padding: const EdgeInsets.all(10),
        child: Wrap(spacing: 8, runSpacing: 8, children: kBoardColors.map((c) =>
            GestureDetector(
              onTap: () { onSelect(c); Navigator.pop(_); },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: c == current ? 26 : 20, height: c == current ? 26 : 20,
                decoration: BoxDecoration(
                  color: c, shape: BoxShape.circle,
                  border: Border.all(
                      color: c == current ? Colors.white : Colors.white30,
                      width: c == current ? 2.5 : 1),
                  boxShadow: c == current
                      ? [const BoxShadow(color: Colors.black45, blurRadius: 4)] : null,
                ),
              ),
            ),
        ).toList()),
      ),
    ],
  );
}

// ── Shape Picker với icon hình thang custom ────────────────────

const _shapes = [
  WhiteboardTool.line,
  WhiteboardTool.rectangle,
  WhiteboardTool.circle,
  WhiteboardTool.triangle,
  WhiteboardTool.trapezoid,
];

class _ShapePickerBtn extends StatelessWidget {
  const _ShapePickerBtn({required this.current, required this.onSelect});
  final WhiteboardTool current;
  final ValueChanged<WhiteboardTool> onSelect;

  @override
  Widget build(BuildContext context) {
    final isShapeSelected = current.isShape;
    return PopupMenuButton<WhiteboardTool>(
      tooltip: 'Hình cơ bản',
      padding: EdgeInsets.zero,
      color: const Color(0xFF1e293b),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      offset: const Offset(0, -230),
      onSelected: onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.symmetric(horizontal: 1),
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: isShapeSelected ? const Color(0xFF3b82f6) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          // Show current shape icon or generic shapes icon
          if (isShapeSelected && current == WhiteboardTool.trapezoid)
            _TrapezoidIcon(color: Colors.white, size: 14)
          else
            Icon(isShapeSelected ? current.icon : Icons.category_outlined,
                size: 18,
                color: isShapeSelected ? Colors.white : Colors.white60),
          const SizedBox(width: 2),
          const Icon(Icons.arrow_drop_up, size: 12, color: Colors.white38),
        ]),
      ),
      itemBuilder: (_) => _shapes.map((tool) => PopupMenuItem(
        value: tool,
        child: Row(children: [
          // Custom icon for trapezoid
          if (tool == WhiteboardTool.trapezoid)
            SizedBox(width: 16, height: 16,
                child: _TrapezoidIcon(
                    color: current == tool
                        ? const Color(0xFF3b82f6) : Colors.white60,
                    size: 16))
          else
            Icon(tool.icon,
                color: current == tool
                    ? const Color(0xFF3b82f6) : Colors.white60,
                size: 16),
          const SizedBox(width: 8),
          Text(tool.label, style: TextStyle(
              color: current == tool
                  ? const Color(0xFF3b82f6) : Colors.white,
              fontSize: 12)),
        ]),
      )).toList(),
    );
  }
}

// ── Custom trapezoid icon ──────────────────────────────────────

class _TrapezoidIcon extends StatelessWidget {
  const _TrapezoidIcon({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(size, size * 0.75),
    painter: _TrapezoidPainter(color: color),
  );
}

class _TrapezoidPainter extends CustomPainter {
  const _TrapezoidPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final path = Path()
      ..moveTo(size.width * 0.2, 0)
      ..lineTo(size.width * 0.8, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_TrapezoidPainter old) => old.color != color;
}

// ── Helpers ───────────────────────────────────────────────────

class _ToolBtn extends StatelessWidget {
  const _ToolBtn({
    required this.icon, required this.label,
    required this.isSelected, required this.onTap,
    this.danger = false,
  });
  final IconData icon; final String label;
  final bool isSelected, danger; final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: GestureDetector(onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.symmetric(horizontal: 1),
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF3b82f6) : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Icon(icon, size: 15,
            color: danger ? Colors.redAccent
                : isSelected ? Colors.white : Colors.white60),
      ),
    ),
  );
}

class _StrokeBtn extends StatelessWidget {
  const _StrokeBtn({required this.current, required this.onChange});
  final double current; final ValueChanged<double> onChange;

  @override
  Widget build(BuildContext context) => PopupMenuButton<double>(
    tooltip: 'Độ dày', color: const Color(0xFF334155),
    padding: EdgeInsets.zero,
    offset: const Offset(0, -150),
    icon: const Icon(Icons.line_weight, color: Colors.white60, size: 18),
    onSelected: onChange,
    itemBuilder: (_) => [2.0, 4.0, 8.0, 14.0].map((w) => PopupMenuItem(
      value: w,
      child: Row(children: [
        Container(width: 50, height: w,
            color: current == w ? const Color(0xFF3b82f6) : Colors.white),
        const SizedBox(width: 8),
        Text('${w.toInt()}px', style: TextStyle(
            color: current == w ? const Color(0xFF3b82f6) : Colors.white,
            fontSize: 12)),
      ]),
    )).toList(),
  );
}

class _PermBtn extends StatelessWidget {
  const _PermBtn({required this.studentCanDraw, required this.onTap});
  final bool studentCanDraw; final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: studentCanDraw ? 'Khoá bảng HS' : 'Cho HS vẽ',
    child: GestureDetector(onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.symmetric(horizontal: 1),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        decoration: BoxDecoration(
          color: studentCanDraw
              ? const Color(0xFF22c55e).withOpacity(0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
              color: studentCanDraw
                  ? const Color(0xFF22c55e).withOpacity(0.5) : Colors.white12),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.draw_outlined, size: 14,
              color: studentCanDraw ? const Color(0xFF22c55e) : Colors.white38),
          const SizedBox(width: 3),
          Text(studentCanDraw ? 'HS: ON' : 'HS: OFF',
              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700,
                  color: studentCanDraw
                      ? const Color(0xFF22c55e) : Colors.white38)),
        ]),
      ),
    ),
  );
}

class _Sep extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: 1, height: 20,
    margin: const EdgeInsets.symmetric(horizontal: 4),
    color: Colors.white12,
  );
}