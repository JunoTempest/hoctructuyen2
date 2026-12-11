import '../entities/user_entity.dart';
import '../repositories/auth_repository.dart';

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