// lib/features/classroom/data/repositories/classroom_repository_impl.dart

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/services/notification_service.dart';
import '../../domain/entities/whiteboard_stroke_entity.dart';
import '../../domain/repositories/classroom_repository.dart';
import '../models/whiteboard_model.dart';

class ClassroomRepositoryImpl implements ClassroomRepository {
  ClassroomRepositoryImpl(this._db, this._notif);
  final FirebaseFirestore _db;
  final NotificationService _notif;

  // ── Firestore refs ─────────────────────────────────────────────
  CollectionReference<Map<String, dynamic>> _strokesCol(String sessionId) =>
      _db.collection(FirestorePaths.sessions).doc(sessionId).collection('strokes');

  DocumentReference<Map<String, dynamic>> _sessionDoc(String sessionId) =>
      _db.collection(FirestorePaths.sessions).doc(sessionId);

  // ── Whiteboard ─────────────────────────────────────────────────
  @override
  Stream<List<WhiteboardStrokeEntity>> watchStrokes(String sessionId) =>
      _strokesCol(sessionId).snapshots().map((s) {
        final list = s.docs
            .map((d) => WhiteboardStrokeModel.fromFirestore(d).toEntity())
            .toList();
        list.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        return list;
      });

  @override
  Future<void> addStroke(WhiteboardStrokeEntity stroke) async {
    final model = WhiteboardStrokeModel.fromEntity(stroke);
    await _strokesCol(stroke.sessionId).doc(stroke.strokeId).set(model.toFirestore());
  }

  @override
  Future<void> clearBoard(String sessionId) async {
    const batchSize = 400;
    while (true) {
      final snap = await _strokesCol(sessionId).limit(batchSize).get();
      if (snap.docs.isEmpty) break;
      final batch = _db.batch();
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }

  @override
  Future<void> updateSessionStatus(String sessionId, String status) =>
      _sessionDoc(sessionId).set({'status': status}, SetOptions(merge: true));

  // ── End session với kiểm tra vắng mặt ─────────────────────────
  @override
  Future<void> endSession({
    required String sessionId,
    required String teacherId,
    required String studentId,
    required String teacherName,
    required String studentName,
    required String courseTitle,
  }) async {
    // 1. Set trạng thái completed
    await _sessionDoc(sessionId).set(
      {'status': 'completed', 'endedAt': FieldValue.serverTimestamp()},
      SetOptions(merge: true),
    );

    // 2. Kiểm tra presence: học sinh có từng join không?
    //    presence/<sessionId>/<studentId> được ghi khi HS join Agora.
    final presenceDoc = await _db
        .collection(FirestorePaths.presence(sessionId))
        .doc(studentId)
        .get();

    final studentJoined = presenceDoc.exists &&
        (presenceDoc.data()?['joinedAt'] != null);

    // 3. Nếu HS không join → ghi thông báo vắng mặt cho GV
    if (!studentJoined) {
      await _notif.sendStudentAbsent(
        teacherId:   teacherId,
        studentName: studentName,
        courseTitle: courseTitle,
      );
    }
  }
}
