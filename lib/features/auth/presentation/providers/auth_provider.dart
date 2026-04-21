// lib/features/auth/presentation/providers/auth_provider.dart
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/constants/app_enums.dart';
import '../../../../core/di/firebase_providers.dart';
import '../../../../core/di/repository_providers.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/auth_usecases.dart';
import 'auth_state.dart';

part 'auth_provider.g.dart';

// ── Auth stream ───────────────────────────────────────────────
@Riverpod(keepAlive: true)
Stream<UserEntity?> authStateStream(Ref ref) {
  final repo = ref.watch(authRepositoryProvider);
  return repo.watchAuthState();
}

@Riverpod(keepAlive: true)
AuthRepository authRepository(Ref ref) => AuthRepositoryImpl(
      firebaseAuth: ref.read(firebaseAuthProvider),
      firestore:    ref.read(firebaseFirestoreProvider),
    );

// ── ViewModel ─────────────────────────────────────────────────
@riverpod
class AuthViewModel extends _$AuthViewModel {
  @override
  AuthState build() => const AuthIdle();

  Future<void> login({
    required String email,
    required String password,
  }) async {
    state = const AuthLoading();
    try {
      final user = await LoginUseCase(ref.read(authRepositoryProvider))
          .call(email: email, password: password);

      // Admin chỉ login từ web admin — chặn ở app mobile
      if (user.isAdmin) {
        state = const AuthFailure('Tài khoản Admin không dùng app này.');
        return;
      }
      state = AuthSuccess(user);
    } catch (e) {
      state = AuthFailure(_friendlyError(e));
    }
  }

  Future<void> registerStudent({
    required String email,
    required String password,
    required String displayName,
    required String phoneNumber,
    required String currentGrade,
  }) async {
    state = const AuthLoading();
    try {
      final user = await RegisterStudentUseCase(ref.read(authRepositoryProvider))
          .call(
            email:        email,
            password:     password,
            displayName:  displayName,
            phoneNumber:  phoneNumber,
            currentGrade: currentGrade,
          );
      state = AuthSuccess(user);
    } catch (e) {
      state = AuthFailure(_friendlyError(e));
    }
  }

  Future<void> registerTeacher({
    required String email,
    required String password,
    required String displayName,
    required String phoneNumber,
    required String cccdFrontUrl,
    required String cccdBackUrl,
    required List<String> degreeUrls,
    String? studentCardUrl,
    String? transcriptUrl,
  }) async {
    state = const AuthLoading();
    try {
      final user = await RegisterTeacherUseCase(ref.read(authRepositoryProvider))
          .call(
            email:          email,
            password:       password,
            displayName:    displayName,
            phoneNumber:    phoneNumber,
            cccdFrontUrl:   cccdFrontUrl,
            cccdBackUrl:    cccdBackUrl,
            degreeUrls:     degreeUrls,
            studentCardUrl: studentCardUrl,
            transcriptUrl:  transcriptUrl,
          );
      state = AuthSuccess(user);
    } catch (e) {
      state = AuthFailure(_friendlyError(e));
    }
  }

  Future<void> logout() async {
    await LogoutUseCase(ref.read(authRepositoryProvider)).call();
    state = const AuthIdle();
  }

  void reset() => state = const AuthIdle();

  String _friendlyError(Object e) {
    final msg = e.toString();
    if (msg.contains('user-not-found') || msg.contains('wrong-password') ||
        msg.contains('invalid-credential')) {
      return 'Email hoặc mật khẩu không đúng';
    }
    if (msg.contains('email-already-in-use')) return 'Email đã được sử dụng';
    if (msg.contains('weak-password')) return 'Mật khẩu quá yếu';
    if (msg.contains('network')) return 'Lỗi kết nối mạng';
    return 'Đã xảy ra lỗi: $msg';
  }
}
