// lib/features/sessions/data/datasources/session_detail_remote_datasource.dart

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../../core/constants/firestore_paths.dart';

class SessionDetailRemoteDatasource {
  final FirebaseFirestore _db;
  const SessionDetailRemoteDatasource(this._db);

  Stream<List<Map<String, dynamic>>> streamDocuments(String sessionId) {
    return _db
        .collection(FirestorePaths.sessions)
        .doc(sessionId)
        .collection('documents')
        .orderBy('addedAt')
        .snapshots()
        .map((s) => s.docs.map((d) => {'id': d.id, ...d.data()}).toList());
  }

  Future<void> addDocument({
    required String sessionId,
    required String url,
    required String title,
    required String type,
    required String addedBy,
    required String addedByName,
  }) async {
    await _db
        .collection(FirestorePaths.sessions)
        .doc(sessionId)
        .collection('documents')
        .add({
      'url': url,
      'title': title,
      'type': type,
      'addedBy': addedBy,
      'addedByName': addedByName,
      'addedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteDocument({
    required String sessionId,
    required String documentId,
  }) async {
    await _db
        .collection(FirestorePaths.sessions)
        .doc(sessionId)
        .collection('documents')
        .doc(documentId)
        .delete();
  }

  Future<void> updateTeacherNote({
    required String sessionId,
    required String note,
  }) async {
    await _db
        .collection(FirestorePaths.sessions)
        .doc(sessionId)
        .update({'teacherNote': note});
  }

  Future<void> updateSessionTitle({
    required String sessionId,
    required String title,
  }) async {
    await _db
        .collection(FirestorePaths.sessions)
        .doc(sessionId)
        .update({'title': title});
  }
}
