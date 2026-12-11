import '../../../../core/constants/app_enums.dart';
import 'teacher_info_entity.dart';
import 'payment_info_entity.dart';
import 'student_info_entity.dart';

class UserEntity {
  const UserEntity({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
    required this.createdAt,
    required this.isActive,
    this.photoUrl,
    this.bio,
    this.phoneNumber,
    this.teacher,
    this.payment,
    this.student,
  });

  final String id;
  final String email;
  final String displayName;
  final UserRole role;
  final DateTime createdAt;
  final bool isActive;

  final String? photoUrl;
  final String? bio;
  final String? phoneNumber;

  final TeacherInfoEntity? teacher; // only for teachers
  final PaymentInfoEntity? payment; // only for students
  final StudentInfoEntity? student; // only for students

  bool get isTeacher => role == UserRole.teacher;
  bool get isStudent => role == UserRole.student;
  bool get isAdmin => role == UserRole.admin;

  bool get isTeacherActive =>
      isTeacher &&
          teacher?.status == TeacherStatus.active &&
          isActive;

  bool get isTeacherPending =>
      isTeacher &&
          teacher?.status == TeacherStatus.pendingApproval;

  String get initials {
    final parts = displayName.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return displayName.isEmpty ? '?' : displayName[0].toUpperCase();
  }

  get subjects => null;
}