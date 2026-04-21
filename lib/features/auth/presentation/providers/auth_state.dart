// lib/features/auth/presentation/providers/auth_state.dart
import '../../domain/entities/user_entity.dart';

sealed class AuthState {
  const AuthState();
}
class AuthIdle    extends AuthState { const AuthIdle(); }
class AuthLoading extends AuthState { const AuthLoading(); }
class AuthSuccess extends AuthState {
  const AuthSuccess(this.user);
  final UserEntity user;
}
class AuthFailure extends AuthState {
  const AuthFailure(this.message);
  final String message;
}
