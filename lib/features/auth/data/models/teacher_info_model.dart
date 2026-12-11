import '../../../../core/constants/app_enums.dart';
import '../../domain/entities/teacher_info_entity.dart';

class TeacherInfoModel {
  const TeacherInfoModel({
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

  final String? status;
  final List<String>? subjects;
  final double? rating;
  final int? totalSessions;

  final String? cccdFrontUrl;
  final String? cccdBackUrl;
  final List<String>? degreeUrls;
  final String? studentCardUrl;
  final String? transcriptUrl;

  factory TeacherInfoModel.fromMap(Map<String, dynamic> d) {
    if (!d.containsKey('teacherStatus')) return const TeacherInfoModel();

    return TeacherInfoModel(
      status: d['teacherStatus'],
      subjects: (d['subjects'] as List?)?.cast<String>(),
      rating: (d['rating'] as num?)?.toDouble(),
      totalSessions: d['totalSessions'],
      cccdFrontUrl: d['cccdFrontUrl'],
      cccdBackUrl: d['cccdBackUrl'],
      degreeUrls: (d['degreeUrls'] as List?)?.cast<String>(),
      studentCardUrl: d['studentCardUrl'],
      transcriptUrl: d['transcriptUrl'],
    );
  }

  Map<String, dynamic>? toMap() => {
    if (status != null) 'teacherStatus': status,
    if (subjects != null) 'subjects': subjects,
    if (rating != null) 'rating': rating,
    if (totalSessions != null) 'totalSessions': totalSessions,
    if (cccdFrontUrl != null) 'cccdFrontUrl': cccdFrontUrl,
    if (cccdBackUrl != null) 'cccdBackUrl': cccdBackUrl,
    if (degreeUrls != null) 'degreeUrls': degreeUrls,
    if (studentCardUrl != null) 'studentCardUrl': studentCardUrl,
    if (transcriptUrl != null) 'transcriptUrl': transcriptUrl,
  };

  TeacherInfoEntity toEntity() => TeacherInfoEntity(
    status: status == null
        ? null
        : TeacherStatusX.fromString(status!),
    subjects: subjects,
    rating: rating,
    totalSessions: totalSessions,
    cccdFrontUrl: cccdFrontUrl,
    cccdBackUrl: cccdBackUrl,
    degreeUrls: degreeUrls,
    studentCardUrl: studentCardUrl,
    transcriptUrl: transcriptUrl,
  );
}