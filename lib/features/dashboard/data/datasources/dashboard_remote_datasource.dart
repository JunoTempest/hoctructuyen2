// lib/features/dashboard/data/datasources/dashboard_remote_datasource.dart

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/constants/firestore_paths.dart';

class DashboardRemoteDatasource {
  final FirebaseFirestore _db;
  const DashboardRemoteDatasource(this._db);

  // ── Sessions ──────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> fetchUpcomingSessions(
      String userId, bool isTeacher) async {
    final field = isTeacher ? 'teacherId' : 'studentId';
    final snap = await _db
        .collection(FirestorePaths.sessions)
        .where(field, isEqualTo: userId)
        .where('status', whereIn: ['scheduled', 'ongoing'])
        .limit(20)
        .get();
    return snap.docs.map((d) => {'id': d.id, ...d.data()}).toList();
  }

  // ── Stats ─────────────────────────────────────────────────────
  Future<int> countCompletedSessions(String userId, bool isTeacher) async {
    final field = isTeacher ? 'teacherId' : 'studentId';
    final snap = await _db
        .collection(FirestorePaths.sessions)
        .where(field, isEqualTo: userId)
        .where('status', isEqualTo: 'completed')
        .count()
        .get();
    return snap.count ?? 0;
  }

  Future<int> countActiveCourses(String userId, bool isTeacher) async {
    if (isTeacher) {
      final snap = await _db
          .collection(FirestorePaths.courses)
          .where('teacherId', isEqualTo: userId)
          .where('status', isEqualTo: 'open')
          .count()
          .get();
      return snap.count ?? 0;
    } else {
      final snap = await _db
          .collection(FirestorePaths.enrollments)
          .where('studentId', isEqualTo: userId)
          .where('status', isEqualTo: 'confirmed')
          .count()
          .get();
      return snap.count ?? 0;
    }
  }

  Future<int> countTotalStudents(String teacherId) async {
    final snap = await _db
        .collection(FirestorePaths.enrollments)
        .where('teacherId', isEqualTo: teacherId)
        .where('status', isEqualTo: 'confirmed')
        .count()
        .get();
    return snap.count ?? 0;
  }

  // ── Notifications ─────────────────────────────────────────────
  Stream<List<Map<String, dynamic>>> streamNotifications(String userId) {
    return _db
        .collection(FirestorePaths.notifications)
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((s) => s.docs.map((d) => {'id': d.id, ...d.data()}).toList());
  }

  Future<void> markAllRead(String userId) async {
    final snap = await _db
        .collection(FirestorePaths.notifications)
        .where('userId', isEqualTo: userId)
        .where('read', isEqualTo: false)
        .get();
    final batch = _db.batch();
    for (final doc in snap.docs) {
      batch.update(doc.reference, {'read': true});
    }
    await batch.commit();
  }

  Future<void> markOneRead(String notificationId) =>
      _db.collection(FirestorePaths.notifications).doc(notificationId).update(
          {'read': true});
}
