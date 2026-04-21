// lib/features/auth/domain/usecases/auth_usecases.dart
import '../../../../core/constants/app_enums.dart';
import '../entities/user_entity.dart';
import '../repositories/auth_repository.dart';

class LoginUseCase {
  const LoginUseCase(this._repo);
  final AuthRepository _repo;

  Future<UserEntity> call({
    required String email,
    required String password,
  }) {
    if (email.trim().isEmpty) throw ArgumentError('Vui lòng nhập email');
    if (password.isEmpty)     throw ArgumentError('Vui lòng nhập mật khẩu');
    return _repo.login(email: email.trim(), password: password);
  }
}

class RegisterStudentUseCase {
  const RegisterStudentUseCase(this._repo);
  final AuthRepository _repo;

  Future<UserEntity> call({
    required String email,
    required String password,
    required String displayName,
    required String phoneNumber,
    required String currentGrade,
  }) {
    if (email.trim().isEmpty)       throw ArgumentError('Vui lòng nhập email');
    if (password.length < 6)        throw ArgumentError('Mật khẩu tối thiểu 6 ký tự');
    if (displayName.trim().isEmpty) throw ArgumentError('Vui lòng nhập họ tên');
    return _repo.registerStudent(
      email:        email.trim(),
      password:     password,
      displayName:  displayName.trim(),
      phoneNumber:  phoneNumber.trim(),
      currentGrade: currentGrade,
    );
  }
}

class RegisterTeacherUseCase {
  const RegisterTeacherUseCase(this._repo);
  final AuthRepository _repo;

  Future<UserEntity> call({
    required String email,
    required String password,
    required String displayName,
    required String phoneNumber,
    required String cccdFrontUrl,
    required String cccdBackUrl,
    required List<String> degreeUrls,
    String? studentCardUrl,
    String? transcriptUrl,
  }) {
    if (email.trim().isEmpty)       throw ArgumentError('Vui lòng nhập email');
    if (password.length < 6)        throw ArgumentError('Mật khẩu tối thiểu 6 ký tự');
    if (displayName.trim().isEmpty) throw ArgumentError('Vui lòng nhập họ tên');
    if (cccdFrontUrl.isEmpty)       throw ArgumentError('Vui lòng tải ảnh CCCD mặt trước');
    if (cccdBackUrl.isEmpty)        throw ArgumentError('Vui lòng tải ảnh CCCD mặt sau');
    return _repo.registerTeacher(
      email:          email.trim(),
      password:       password,
      displayName:    displayName.trim(),
      phoneNumber:    phoneNumber.trim(),
      cccdFrontUrl:   cccdFrontUrl,
      cccdBackUrl:    cccdBackUrl,
      degreeUrls:     degreeUrls,
      studentCardUrl: studentCardUrl,
      transcriptUrl:  transcriptUrl,
    );
  }
}

class LogoutUseCase {
  const LogoutUseCase(this._repo);
  final AuthRepository _repo;
  Future<void> call() => _repo.logout();
}
