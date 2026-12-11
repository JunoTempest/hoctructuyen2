import '../../../../core/constants/app_enums.dart';

class TeacherInfoEntity {
  const TeacherInfoEntity({
    this.status,
    this.subjects,
    this.rating,
    this.totalSessions,
    this.cccdFrontUrl,
    this.cccdBackUrl,
    this.degreeUrls,
    this.studentCardUrl,
    this.transcriptUrl,
  });

  final TeacherStatus? status;
  final List<String>? subjects;
  final double? rating;
  final int? totalSessions;

  final String? cccdFrontUrl;
  final String? cccdBackUrl;
  final List<String>? degreeUrls;
  final String? studentCardUrl;
  final String? transcriptUrl;
}