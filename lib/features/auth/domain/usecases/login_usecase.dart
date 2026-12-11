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