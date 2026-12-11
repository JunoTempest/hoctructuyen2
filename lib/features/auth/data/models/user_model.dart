import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/constants/app_enums.dart';

import '../../domain/entities/user_entity.dart';
import 'teacher_info_model.dart';
import 'payment_info_model.dart';
import 'student_info_model.dart';

class UserModel {
  const UserModel({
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
  final String role;
  final DateTime createdAt;
  final bool isActive;

  final String? photoUrl;
  final String? bio;
  final String? phoneNumber;

  final TeacherInfoModel? teacher;
  final PaymentInfoModel? payment;
  final StudentInfoModel? student;

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>? ?? {};

    return UserModel(
      id: doc.id,
      email: d['email'] ?? '',
      displayName: d['displayName'] ?? '',
      role: d['role'] ?? 'student',
      createdAt: d['createdAt'] is Timestamp
          ? (d['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      isActive: d['isActive'] ?? true,
      photoUrl: d['photoUrl'],
      bio: d['bio'],
      phoneNumber: d['phoneNumber'],
      teacher: TeacherInfoModel.fromMap(d),
      payment: PaymentInfoModel.fromMap(d),
      student: StudentInfoModel.fromMap(d),
    );
  }

  Map<String, dynamic> toFirestore() => {
    'email': email,
    'displayName': displayName,
    'role': role,
    'isActive': isActive,
    'createdAt': FieldValue.serverTimestamp(),
    if (photoUrl != null) 'photoUrl': photoUrl,
    if (bio != null) 'bio': bio,
    if (phoneNumber != null) 'phoneNumber': phoneNumber,
    ...?teacher?.toMap(),
    ...?payment?.toMap(),
    ...?student?.toMap(),
  };

  UserEntity toEntity() => UserEntity(
    id: id,
    email: email,
    displayName: displayName,
    role: UserRoleX.fromString(role),
    createdAt: createdAt,
    isActive: isActive,
    photoUrl: photoUrl,
    bio: bio,
    phoneNumber: phoneNumber,
    teacher: teacher?.toEntity(),
    payment: payment?.toEntity(),
    student: student?.toEntity(),
  );
}