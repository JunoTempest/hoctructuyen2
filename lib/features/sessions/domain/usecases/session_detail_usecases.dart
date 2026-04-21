// lib/features/sessions/domain/usecases/session_detail_usecases.dart

import '../entities/session_document_entity.dart';
import '../repositories/session_detail_repository.dart';

class WatchSessionDocuments {
  final SessionDetailRepository _repo;
  const WatchSessionDocuments(this._repo);

  Stream<List<SessionDocumentEntity>> call(String sessionId) =>
      _repo.watchDocuments(sessionId);
}

class AddSessionDocument {
  final SessionDetailRepository _repo;
  const AddSessionDocument(this._repo);

  Future<void> call({
    required String sessionId,
    required String url,
    required String title,
    required String type,
    required String addedBy,
    required String addedByName,
  }) =>
      _repo.addDocument(
        sessionId: sessionId,
        url: url,
        title: title,
        type: type,
        addedBy: addedBy,
        addedByName: addedByName,
      );
}

class DeleteSessionDocument {
  final SessionDetailRepository _repo;
  const DeleteSessionDocument(this._repo);

  Future<void> call({
    required String sessionId,
    required String documentId,
  }) =>
      _repo.deleteDocument(sessionId: sessionId, documentId: documentId);
}

class UpdateTeacherNote {
  final SessionDetailRepository _repo;
  const UpdateTeacherNote(this._repo);

  Future<void> call({required String sessionId, required String note}) =>
      _repo.updateTeacherNote(sessionId: sessionId, note: note);
}

class UpdateSessionTitle {
  final SessionDetailRepository _repo;
  const UpdateSessionTitle(this._repo);

  Future<void> call({required String sessionId, required String title}) =>
      _repo.updateSessionTitle(sessionId: sessionId, title: title);
}
