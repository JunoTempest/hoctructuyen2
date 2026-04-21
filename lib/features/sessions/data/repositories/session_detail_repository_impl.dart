// lib/features/sessions/data/repositories/session_detail_repository_impl.dart

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/session_document_entity.dart';
import '../../domain/repositories/session_detail_repository.dart';
import '../datasources/session_detail_remote_datasource.dart';

class SessionDetailRepositoryImpl implements SessionDetailRepository {
  final SessionDetailRemoteDatasource _remote;
  const SessionDetailRepositoryImpl(this._remote);

  @override
  Stream<List<SessionDocumentEntity>> watchDocuments(String sessionId) {
    return _remote.streamDocuments(sessionId).map(
          (list) => list.map(_mapDoc).toList(),
        );
  }

  SessionDocumentEntity _mapDoc(Map<String, dynamic> d) {
    final ts = d['addedAt'];
    return SessionDocumentEntity(
      id: d['id'] as String,
      url: d['url'] as String? ?? '',
      title: d['title'] as String? ?? 'Tài liệu',
      type: d['type'] as String? ?? 'link',
      addedBy: d['addedBy'] as String?,
      addedByName: d['addedByName'] as String?,
      addedAt: ts is Timestamp ? ts.toDate() : null,
    );
  }

  @override
  Future<void> addDocument({
    required String sessionId,
    required String url,
    required String title,
    required String type,
    required String addedBy,
    required String addedByName,
  }) =>
      _remote.addDocument(
        sessionId: sessionId,
        url: url,
        title: title,
        type: type,
        addedBy: addedBy,
        addedByName: addedByName,
      );

  @override
  Future<void> deleteDocument({
    required String sessionId,
    required String documentId,
  }) =>
      _remote.deleteDocument(sessionId: sessionId, documentId: documentId);

  @override
  Future<void> updateTeacherNote({
    required String sessionId,
    required String note,
  }) =>
      _remote.updateTeacherNote(sessionId: sessionId, note: note);

  @override
  Future<void> updateSessionTitle({
    required String sessionId,
    required String title,
  }) =>
      _remote.updateSessionTitle(sessionId: sessionId, title: title);
}
