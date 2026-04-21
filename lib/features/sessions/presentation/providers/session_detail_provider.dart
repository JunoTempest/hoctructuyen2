// lib/features/sessions/presentation/providers/session_detail_provider.dart

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/di/firebase_providers.dart';
import '../../data/datasources/session_detail_remote_datasource.dart';
import '../../data/repositories/session_detail_repository_impl.dart';
import '../../domain/entities/session_document_entity.dart';
import '../../domain/repositories/session_detail_repository.dart';
import '../../domain/usecases/session_detail_usecases.dart';

part 'session_detail_provider.g.dart';

// ── DI wiring ─────────────────────────────────────────────────
@riverpod
SessionDetailRemoteDatasource sessionDetailRemoteDatasource(Ref ref) =>
    SessionDetailRemoteDatasource(ref.read(firebaseFirestoreProvider));

@riverpod
SessionDetailRepository sessionDetailRepository(Ref ref) =>
    SessionDetailRepositoryImpl(
        ref.read(sessionDetailRemoteDatasourceProvider));

@riverpod
WatchSessionDocuments watchSessionDocuments(Ref ref) =>
    WatchSessionDocuments(ref.read(sessionDetailRepositoryProvider));

@riverpod
AddSessionDocument addSessionDocument(Ref ref) =>
    AddSessionDocument(ref.read(sessionDetailRepositoryProvider));

@riverpod
DeleteSessionDocument deleteSessionDocument(Ref ref) =>
    DeleteSessionDocument(ref.read(sessionDetailRepositoryProvider));

@riverpod
UpdateTeacherNote updateTeacherNote(Ref ref) =>
    UpdateTeacherNote(ref.read(sessionDetailRepositoryProvider));

@riverpod
UpdateSessionTitle updateSessionTitle(Ref ref) =>
    UpdateSessionTitle(ref.read(sessionDetailRepositoryProvider));

// ── State ─────────────────────────────────────────────────────
@riverpod
Stream<List<SessionDocumentEntity>> sessionDocuments(
    Ref ref, String sessionId) {
  return ref.read(watchSessionDocumentsProvider).call(sessionId);
}
