import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../features/auth/domain/usecases/login_usecase.dart';
import '../../features/auth/domain/usecases/logout_usecase.dart';
import '../../features/auth/domain/usecases/register_student_usecase.dart';
import '../../features/auth/domain/usecases/register_teacher_usecase.dart';
import '../../features/courses/domain/usecases/course_usecases.dart';
import 'repository_providers.dart';

part 'usecase_providers.g.dart';

// Auth
@riverpod
LoginUseCase loginUseCase(Ref ref) =>
    LoginUseCase(ref.read(authRepositoryProvider));

@riverpod
RegisterStudentUseCase registerStudentUseCase(Ref ref) =>
    RegisterStudentUseCase(ref.read(authRepositoryProvider));

@riverpod
RegisterTeacherUseCase registerTeacherUseCase(Ref ref) =>
    RegisterTeacherUseCase(ref.read(authRepositoryProvider));

@riverpod
LogoutUseCase logoutUseCase(Ref ref) =>
    LogoutUseCase(ref.read(authRepositoryProvider));

// ── Courses ───────────────────────────────────────────────────
@riverpod
GetOpenCoursesUseCase getOpenCoursesUseCase(Ref ref) =>
    GetOpenCoursesUseCase(ref.read(courseRepositoryProvider));

@riverpod
GetCourseUseCase getCourseUseCase(Ref ref) =>
    GetCourseUseCase(ref.read(courseRepositoryProvider));

@riverpod
CreateCourseUseCase createCourseUseCase(Ref ref) =>
    CreateCourseUseCase(ref.read(courseRepositoryProvider));

@riverpod
EnrollCourseUseCase enrollCourseUseCase(Ref ref) =>
    EnrollCourseUseCase(ref.read(courseRepositoryProvider));

@riverpod
ConfirmEnrollmentUseCase confirmEnrollmentUseCase(Ref ref) =>
    ConfirmEnrollmentUseCase(ref.read(courseRepositoryProvider));

@riverpod
CancelEnrollmentUseCase cancelEnrollmentUseCase(Ref ref) =>
    CancelEnrollmentUseCase(ref.read(courseRepositoryProvider));

@riverpod
WatchStudentEnrollmentsUseCase watchStudentEnrollmentsUseCase(Ref ref) =>
    WatchStudentEnrollmentsUseCase(ref.read(courseRepositoryProvider));
