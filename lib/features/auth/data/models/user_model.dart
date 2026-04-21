import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/constants/app_enums.dart';
import '../../domain/entities/user_entity.dart';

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
    this.subjects,
    this.rating,
    this.totalSessions,
    this.phoneNumber,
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
    this.currentGrade,
    this.studentNote,
  });

  final String id, email, displayName, role;
  final DateTime createdAt;
  final bool isActive;
  final String? photoUrl, bio, phoneNumber;
  final List<String>? subjects;
  final double? rating;
  final int? totalSessions;
  final String? teacherStatus;
  final String? cccdFrontUrl, cccdBackUrl;
  final List<String>? degreeUrls;
  final String? studentCardUrl, transcriptUrl;
  final String? bankAccountNumber, bankAccountName, bankName, bankQrUrl;
  final String? currentGrade, studentNote;

  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    final d = doc.data() as Map<String, dynamic>;
    return UserModel(
      id:            doc.id,
      email:         d['email']       as String? ?? '',
      displayName:   d['displayName'] as String? ?? '',
      role:          d['role']        as String? ?? 'student',
      createdAt:     d['createdAt'] is Timestamp
          ? (d['createdAt'] as Timestamp).toDate() : DateTime.now(),
      isActive:      d['isActive'] as bool? ?? true,
      photoUrl:      d['photoUrl']      as String?,
      bio:           d['bio']           as String?,
      phoneNumber:   d['phoneNumber']   as String?,
      subjects:      (d['subjects'] as List<dynamic>?)?.cast<String>(),
      rating:        (d['rating'] as num?)?.toDouble(),
      totalSessions: d['totalSessions'] as int?,
      teacherStatus: d['teacherStatus'] as String?,
      cccdFrontUrl:  d['cccdFrontUrl']  as String?,
      cccdBackUrl:   d['cccdBackUrl']   as String?,
      degreeUrls:    (d['degreeUrls'] as List<dynamic>?)?.cast<String>(),
      studentCardUrl: d['studentCardUrl'] as String?,
      transcriptUrl:  d['transcriptUrl']  as String?,
      bankAccountNumber: d['bankAccountNumber'] as String?,
      bankAccountName:   d['bankAccountName']   as String?,
      bankName:          d['bankName']           as String?,
      bankQrUrl:         d['bankQrUrl']          as String?,
      currentGrade:  d['currentGrade']  as String?,
      studentNote:   d['studentNote']   as String?,
    );
  }

  Map<String, dynamic> toFirestore() => {
        'email':        email,
        'displayName':  displayName,
        'role':         role,
        'createdAt':    FieldValue.serverTimestamp(),
        'isActive':     isActive,
        if (photoUrl         != null) 'photoUrl':         photoUrl,
        if (bio              != null) 'bio':              bio,
        if (phoneNumber      != null) 'phoneNumber':      phoneNumber,
        if (subjects         != null) 'subjects':         subjects,
        if (teacherStatus    != null) 'teacherStatus':    teacherStatus,
        if (cccdFrontUrl     != null) 'cccdFrontUrl':     cccdFrontUrl,
        if (cccdBackUrl      != null) 'cccdBackUrl':      cccdBackUrl,
        if (degreeUrls       != null) 'degreeUrls':       degreeUrls,
        if (studentCardUrl   != null) 'studentCardUrl':   studentCardUrl,
        if (transcriptUrl    != null) 'transcriptUrl':    transcriptUrl,
        if (bankAccountNumber != null) 'bankAccountNumber': bankAccountNumber,
        if (bankAccountName  != null) 'bankAccountName':  bankAccountName,
        if (bankName         != null) 'bankName':         bankName,
        if (bankQrUrl        != null) 'bankQrUrl':        bankQrUrl,
        if (currentGrade     != null) 'currentGrade':     currentGrade,
        if (studentNote      != null) 'studentNote':      studentNote,
      };

  UserEntity toEntity() => UserEntity(
        id:            id,
        email:         email,
        displayName:   displayName,
        role:          UserRoleX.fromString(role),
        createdAt:     createdAt,
        isActive:      isActive,
        photoUrl:      photoUrl,
        bio:           bio,
        phoneNumber:   phoneNumber,
        subjects:      subjects,
        rating:        rating,
        totalSessions: totalSessions,
        teacherStatus: teacherStatus != null
            ? TeacherStatusX.fromString(teacherStatus!) : null,
        cccdFrontUrl:  cccdFrontUrl,
        cccdBackUrl:   cccdBackUrl,
        degreeUrls:    degreeUrls,
        studentCardUrl: studentCardUrl,
        transcriptUrl:  transcriptUrl,
        bankAccountNumber: bankAccountNumber,
        bankAccountName:   bankAccountName,
        bankName:          bankName,
        bankQrUrl:         bankQrUrl,
        currentGrade:  currentGrade,
        studentNote:   studentNote,
      );
}
