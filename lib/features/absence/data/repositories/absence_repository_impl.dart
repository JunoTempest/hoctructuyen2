// lib/features/absence/data/repositories/absence_repository_impl.dart

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/services/notification_service.dart';
import '../../domain/entities/absence_entity.dart';
import '../../domain/repositories/absence_repository.dart';
import '../models/absence_model.dart';

class AbsenceRepositoryImpl implements AbsenceRepository {
  const AbsenceRepositoryImpl(this._db, this._notif);
  final FirebaseFirestore   _db;
  final NotificationService _notif;

  @override
  Future<AbsenceEntity> requestAbsence({
    required String sessionId,
    required String studentId,
    required String teacherId,
    required String courseTitle,
    required String studentName,
    required String reason,
    DateTime? sessionTime,
  }) async {
    final ref = _db.collection(FirestorePaths.absences).doc();
    final model = AbsenceModel(
      id:          ref.id,
      sessionId:   sessionId,
      studentId:   studentId,
      teacherId:   teacherId,
      courseTitle: courseTitle,
      studentName: studentName,
      reason:      reason,
      status:      'pending',
      createdAt:   DateTime.now(),
      sessionTime: sessionTime,
    );
    await ref.set(model.toFirestore());

    // Thông báo cho giáo viên: có đơn xin nghỉ mới chờ duyệt
    await _notif.sendNewAbsenceRequest(
      teacherId:   teacherId,
      studentName: studentName,
      courseTitle: courseTitle,
    );

    return model.toEntity();
  }

  @override
  Future<void> reviewAbsence({
    required String absenceId,
    required String studentId,
    required String courseTitle,
    required bool   approved,
  }) async {
    await _db.collection(FirestorePaths.absences).doc(absenceId).update({
      'status':     approved ? 'approved' : 'rejected',
      'reviewedAt': FieldValue.serverTimestamp(),
    });

    // Thông báo cho học sinh: kết quả đơn xin nghỉ
    await _notif.sendAbsenceApproval(
      studentId:   studentId,
      courseTitle: courseTitle,
      approved:    approved,
    );
  }

  @override
  Stream<List<AbsenceEntity>> watchPendingAbsences(String teacherId) =>
      _db
          .collection(FirestorePaths.absences)
          .where('teacherId', isEqualTo: teacherId)
          .where('status',    isEqualTo: 'pending')
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((s) => s.docs
              .map((d) => AbsenceModel.fromFirestore(d).toEntity())
              .toList());

  @override
  Stream<List<AbsenceEntity>> watchStudentAbsences(String studentId) =>
      _db
          .collection(FirestorePaths.absences)
          .where('studentId', isEqualTo: studentId)
          .orderBy('createdAt', descending: true)
          .snapshots()
          .map((s) => s.docs
              .map((d) => AbsenceModel.fromFirestore(d).toEntity())
              .toList());
}
