// lib/features/auth/domain/repositories/auth_repository.dart
import '../entities/user_entity.dart';

abstract class AuthRepository {
  Stream<UserEntity?> watchAuthState();
  Future<UserEntity>  login({required String email, required String password});
  Future<UserEntity>  registerStudent({
    required String email,
    required String password,
    required String displayName,
    required String phoneNumber,
    required String currentGrade,
  });
  Future<UserEntity>  registerTeacher({
    required String email,
    required String password,
    required String displayName,
    required String phoneNumber,
    required String cccdFrontUrl,
    required String cccdBackUrl,
    required List<String> degreeUrls,
    String? studentCardUrl,
    String? transcriptUrl,
  });
  Future<void>        logout();
  Future<UserEntity?> getCurrentUser();
}
