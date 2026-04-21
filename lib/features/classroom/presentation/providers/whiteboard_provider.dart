// lib/features/classroom/presentation/providers/whiteboard_provider.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:uuid/uuid.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../../core/di/firebase_providers.dart';
import '../../domain/entities/whiteboard_stroke_entity.dart';
import 'classroom_provider.dart';

part 'whiteboard_provider.g.dart';

const kBoardColors = [
  Color(0xFF000000),
  Color(0xFFFFFFFF),
  Color(0xFF2563EB),
  Color(0xFFDC2626),
  Color(0xFF16A34A),
  Color(0xFFF59E0B),
  Color(0xFF7C3AED),
  Color(0xFFDB2777),
];

// ── Stream strokes từ Firestore ───────────────────────────────
@riverpod
Stream<List<WhiteboardStrokeEntity>> boardStrokes(
    Ref ref, String sessionId) =>
    ref.watch(watchStrokesUseCaseProvider).call(sessionId);

// ── State ─────────────────────────────────────────────────────
class WhiteboardState {
  const WhiteboardState({
    this.tool        = WhiteboardTool.pen,
    this.color       = const Color(0xFF000000),
    this.strokeWidth = 3.0,
    this.isSyncing   = false,
  });

  final WhiteboardTool tool;
  final Color color;
  final double strokeWidth;
  final bool isSyncing;

  WhiteboardState copyWith({
    WhiteboardTool? tool,
    Color? color,
    double? strokeWidth,
    bool? isSyncing,
  }) =>
      WhiteboardState(
        tool:        tool        ?? this.tool,
        color:       color       ?? this.color,
        strokeWidth: strokeWidth ?? this.strokeWidth,
        isSyncing:   isSyncing   ?? this.isSyncing,
      );
}

// ── ViewModel ─────────────────────────────────────────────────
@riverpod
class WhiteboardViewModel extends _$WhiteboardViewModel {
  final _uuid = const Uuid();
  final List<Offset> _currentPoints = [];
  // Lưu strokeId các nét vừa vẽ để undo
  final List<String> _undoStack = [];

  DateTime _lastNotify = DateTime.fromMillisecondsSinceEpoch(0);
  static const _kThrottle = Duration(milliseconds: 8);

  @override
  WhiteboardState build() => const WhiteboardState();

  void setTool(WhiteboardTool tool) => state = state.copyWith(tool: tool);
  void setColor(Color color) => state = state.copyWith(color: color);
  void setStrokeWidth(double w) => state = state.copyWith(strokeWidth: w);

  // ── Undo: xoá nét vừa vẽ ─────────────────────────────────────
  Future<void> undo(String sessionId) async {
    if (_undoStack.isEmpty) return;
    final strokeId = _undoStack.removeLast();
    try {
      await ref.read(firebaseFirestoreProvider)
          .collection('sessions').doc(sessionId)
          .collection('strokes').doc(strokeId).delete();
      debugPrint('[Whiteboard] undo stroke $strokeId');
    } catch (e) { debugPrint('[Whiteboard] undo error: $e'); }
  }

  bool get canUndo => _undoStack.isNotEmpty;

  // ── Pan start: khởi tạo nét mới ──────────────────────────────
  void onPanStart(Offset point) {
    _currentPoints.clear();
    _currentPoints.add(point);
    _throttledNotify();
  }

  // ── Pan update: thêm điểm, notify có throttle ─────────────────
  void onPanUpdate(Offset point) {
    if (_currentPoints.isEmpty) {
      _currentPoints.add(point);
    } else {
      // Bỏ qua điểm quá gần (< 2px) để giảm noise
      final last = _currentPoints.last;
      final dx = point.dx - last.dx;
      final dy = point.dy - last.dy;
      if (dx * dx + dy * dy < 4.0) return;
      _currentPoints.add(point);
    }
    _throttledNotify();
  }

  void _throttledNotify() {
    final now = DateTime.now();
    if (now.difference(_lastNotify) >= _kThrottle) {
      _lastNotify = now;
      // Trigger rebuild bằng cách emit state mới (giữ nguyên data)
      state = state.copyWith();
    }
  }

  // ── Pan end: sync lên Firestore ───────────────────────────────
  Future<void> onPanEnd(String sessionId) async {
    if (_currentPoints.length < 2) {
      _currentPoints.clear();
      return;
    }

    final user = ref.read(authStateStreamProvider).value;
    if (user == null) {
      _currentPoints.clear();
      return;
    }

    // Tính color + width tuỳ tool
    final Color drawColor;
    final double drawWidth;

    switch (state.tool) {
      case WhiteboardTool.eraser:
        drawColor = const Color(0xFFFFFFFF);
        drawWidth = state.strokeWidth * 4; // tẩy rộng hơn
      case WhiteboardTool.highlighter:
        drawColor = state.color.withOpacity(0.4);
        drawWidth = state.strokeWidth * 3;
      default:
        drawColor = state.color;
        drawWidth = state.strokeWidth;
    }

    // Shape: chỉ lưu điểm đầu và cuối (start, end)
    final savePoints = state.tool.isShape && _currentPoints.length >= 2
        ? [_currentPoints.first, _currentPoints.last]
        : List<Offset>.of(_currentPoints);

    final stroke = WhiteboardStrokeEntity(
      strokeId:    _uuid.v4(),
      sessionId:   sessionId,
      authorId:    user.id,
      points:      savePoints,
      color:       drawColor,
      strokeWidth: drawWidth,
      tool:        state.tool,
      createdAt:   DateTime.now(),
    );

    _currentPoints.clear();
    state = state.copyWith(isSyncing: true);

    try {
      await ref.read(addStrokeUseCaseProvider).call(stroke);
      _undoStack.add(stroke.strokeId);
      // Giới hạn stack 20 nét
      if (_undoStack.length > 20) _undoStack.removeAt(0);
    } finally {
      state = state.copyWith(isSyncing: false);
    }
  }

  // Add text annotation at position
  Future<void> addText(String sessionId, Offset position, String text) async {
    if (text.trim().isEmpty) return;
    final user = ref.read(authStateStreamProvider).value;
    if (user == null) return;
    final stroke = WhiteboardStrokeEntity(
      strokeId:    _uuid.v4(),
      sessionId:   sessionId,
      authorId:    user.id,
      textContent: text,
      points:      [position],
      color:       state.color,
      strokeWidth: state.strokeWidth,
      tool:        WhiteboardTool.text,
      createdAt:   DateTime.now(),
    );
    try {
      await ref.read(addStrokeUseCaseProvider).call(stroke);
      _undoStack.add(stroke.strokeId);
    } catch (e) { debugPrint('[Whiteboard] addText: $e'); }
  }

  Future<void> clearBoard(String sessionId) =>
      ref.read(clearBoardUseCaseProvider).call(sessionId);

  List<Offset> get currentStrokePoints => List.unmodifiable(_currentPoints);
}