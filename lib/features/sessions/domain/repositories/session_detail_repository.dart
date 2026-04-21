// lib/features/sessions/domain/repositories/session_detail_repository.dart

import '../entities/session_document_entity.dart';

abstract interface class SessionDetailRepository {
  /// Stream tài liệu của 1 buổi học (realtime)
  Stream<List<SessionDocumentEntity>> watchDocuments(String sessionId);

  /// Thêm tài liệu
  Future<void> addDocument({
    required String sessionId,
    required String url,
    required String title,
    required String type,
    required String addedBy,
    required String addedByName,
  });

  /// Xoá tài liệu
  Future<void> deleteDocument({
    required String sessionId,
    required String documentId,
  });

  /// Cập nhật ghi chú GV cho buổi học
  Future<void> updateTeacherNote({
    required String sessionId,
    required String note,
  });

  /// Cập nhật tiêu đề buổi học
  Future<void> updateSessionTitle({
    required String sessionId,
    required String title,
  });
}
