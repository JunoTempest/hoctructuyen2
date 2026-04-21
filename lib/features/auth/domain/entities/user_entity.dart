import '../../../../core/constants/app_enums.dart';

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
    this.subjects,
    this.rating,
    this.totalSessions,
    this.phoneNumber,
    // Teacher-specific
    this.teacherStatus,
    this.cccdFrontUrl,
    this.cccdBackUrl,
    this.degreeUrls,
    this.studentCardUrl,
    this.transcriptUrl,
    this.bankAccountNumber,
    this.bankAccountName,
    this.bankName,
    this.bankQrUrl,
    // Student-specific
    this.currentGrade,
    this.studentNote,
  });

  final String id;
  final String email;
  final String displayName;
  final UserRole role;
  final DateTime createdAt;
  final bool isActive;
  final String? photoUrl;
  final String? bio;
  final List<String>? subjects;
  final double? rating;
  final int? totalSessions;
  final String? phoneNumber;

  // Teacher verification
  final TeacherStatus? teacherStatus;
  final String? cccdFrontUrl;
  final String? cccdBackUrl;
  final List<String>? degreeUrls;
  final String? studentCardUrl;
  final String? transcriptUrl;

  // Payment info
  final String? bankAccountNumber;
  final String? bankAccountName;
  final String? bankName;
  final String? bankQrUrl;

  // Student info
  final String? currentGrade;
  final String? studentNote;

  bool get isTeacher => role == UserRole.teacher;
  bool get isStudent  => role == UserRole.student;
  bool get isAdmin    => role == UserRole.admin;

  /// GV đã được duyệt và có thể dạy
  bool get isTeacherActive =>
      isTeacher && teacherStatus == TeacherStatus.active && isActive;

  /// GV đang chờ admin duyệt hồ sơ
  bool get isTeacherPending =>
      isTeacher && teacherStatus == TeacherStatus.pendingApproval;

  String get initials {
    final parts = displayName.trim().split(' ');
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return displayName.isNotEmpty ? displayName[0].toUpperCase() : '?';
  }
}
