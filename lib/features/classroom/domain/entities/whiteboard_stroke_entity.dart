import 'package:flutter/material.dart';

/// Một nét vẽ trên bảng trắng
class WhiteboardStrokeEntity {
  const WhiteboardStrokeEntity({
    required this.strokeId,
    required this.sessionId,
    required this.authorId,
    this.textContent,
    required this.points,
    required this.color,
    required this.strokeWidth,
    required this.tool,
    required this.createdAt,
  });

  final String strokeId;
  final String sessionId;
  final String authorId;
  final String? textContent; // text tool content
  final List<Offset> points; // shapes: [start, end] hoặc [center, edge]
  final Color color;
  final double strokeWidth;
  final WhiteboardTool tool;
  final DateTime createdAt;

  bool get isEraser => tool == WhiteboardTool.eraser;
  bool get isShape  => tool.isShape;
}

enum WhiteboardTool {
  pen, highlighter, eraser, laser,
  // Shapes
  line, rectangle, circle, triangle, trapezoid,
  text,
}

extension WhiteboardToolX on WhiteboardTool {
  bool get isShape => switch (this) {
    WhiteboardTool.line       ||
    WhiteboardTool.rectangle  ||
    WhiteboardTool.circle     ||
    WhiteboardTool.triangle   ||
    WhiteboardTool.trapezoid  => true,
    _                         => false,
  };

  String get label => switch (this) {
    WhiteboardTool.pen         => 'Bút',
    WhiteboardTool.highlighter => 'Highlight',
    WhiteboardTool.eraser      => 'Tẩy',
    WhiteboardTool.laser       => 'Laser',
    WhiteboardTool.line        => 'Đường thẳng',
    WhiteboardTool.rectangle   => 'Hình chữ nhật',
    WhiteboardTool.circle      => 'Hình tròn',
    WhiteboardTool.triangle    => 'Tam giác',
    WhiteboardTool.trapezoid   => 'Hình thang',
    WhiteboardTool.text        => 'Chữ',
  };

  IconData get icon => switch (this) {
    WhiteboardTool.pen         => Icons.edit_outlined,
    WhiteboardTool.highlighter => Icons.highlight_outlined,
    WhiteboardTool.eraser      => Icons.auto_fix_normal_outlined,
    WhiteboardTool.laser       => Icons.lens_outlined,
    WhiteboardTool.line        => Icons.remove,
    WhiteboardTool.rectangle   => Icons.crop_square_outlined,
    WhiteboardTool.circle      => Icons.circle_outlined,
    WhiteboardTool.triangle    => Icons.change_history_outlined,
    WhiteboardTool.trapezoid   => Icons.filter_none, // placeholder - toolbar dùng CustomPainter
    WhiteboardTool.text        => Icons.title,
  };
}