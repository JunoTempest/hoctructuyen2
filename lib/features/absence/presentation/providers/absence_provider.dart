// lib/features/absence/presentation/providers/absence_provider.dart

import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/di/firebase_providers.dart';
import '../../../../core/di/notification_providers.dart';
import '../../../../features/auth/presentation/providers/auth_provider.dart'; // ← đúng path
import '../../data/repositories/absence_repository_impl.dart';
import '../../domain/entities/absence_entity.dart';
import '../../domain/repositories/absence_repository.dart';
import '../../domain/usecases/absence_usecases.dart';

part 'absence_provider.g.dart';

@Riverpod(keepAlive: true)
AbsenceRepository absenceRepository(Ref ref) => AbsenceRepositoryImpl(
  ref.read(firebaseFirestoreProvider),
  ref.read(notificationServiceProvider),
);

@riverpod
RequestAbsenceUseCase requestAbsenceUseCase(Ref ref) =>
    RequestAbsenceUseCase(ref.read(absenceRepositoryProvider));

@riverpod
ReviewAbsenceUseCase reviewAbsenceUseCase(Ref ref) =>
    ReviewAbsenceUseCase(ref.read(absenceRepositoryProvider));

@riverpod
WatchPendingAbsencesUseCase watchPendingAbsencesUseCase(Ref ref) =>
    WatchPendingAbsencesUseCase(ref.read(absenceRepositoryProvider));

@riverpod
WatchStudentAbsencesUseCase watchStudentAbsencesUseCase(Ref ref) =>
    WatchStudentAbsencesUseCase(ref.read(absenceRepositoryProvider));

@riverpod
Stream<List<AbsenceEntity>> pendingAbsences(Ref ref) {
  final user = ref.watch(authStateStreamProvider).value;
  if (user == null || !user.isTeacher) return const Stream.empty();
  return ref.read(watchPendingAbsencesUseCaseProvider).call(user.id);
}

@riverpod
int pendingAbsenceCount(Ref ref) =>
    ref.watch(pendingAbsencesProvider).asData?.value.length ?? 0;

@riverpod
Stream<List<AbsenceEntity>> myAbsences(Ref ref) {
  final user = ref.watch(authStateStreamProvider).value;
  if (user == null || user.isTeacher) return const Stream.empty();
  return ref.read(watchStudentAbsencesUseCaseProvider).call(user.id);
}

@riverpod
class AbsenceActionsNotifier extends _$AbsenceActionsNotifier {
  @override
  AsyncValue<void> build() => const AsyncData(null);

  Future<bool> requestAbsence({
    required String sessionId,
    required String teacherId,
    required String courseTitle,
    required String reason,
    DateTime? sessionTime,
  }) async {
    final user = ref.read(authStateStreamProvider).value;
    if (user == null) return false;
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() =>
        ref.read(requestAbsenceUseCaseProvider).call(
          sessionId:   sessionId,
          studentId:   user.id,
          teacherId:   teacherId,
          courseTitle: courseTitle,
          studentName: user.displayName,
          reason:      reason,
          sessionTime: sessionTime,
        ));
    state = result.hasError
        ? AsyncError(result.error!, result.stackTrace!)
        : const AsyncData(null);
    return !result.hasError;
  }

  Future<bool> reviewAbsence({
    required String absenceId,
    required String studentId,
    required String courseTitle,
    required bool   approved,
  }) async {
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() =>
        ref.read(reviewAbsenceUseCaseProvider).call(
          absenceId:   absenceId,
          studentId:   studentId,
          courseTitle: courseTitle,
          approved:    approved,
        ));
    state = result.hasError
        ? AsyncError(result.error!, result.stackTrace!)
        : const AsyncData(null);
    return !result.hasError;
  }
}