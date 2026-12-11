import '../../domain/entities/student_info_entity.dart';

class StudentInfoModel {
  const StudentInfoModel({
    this.currentGrade,
    this.note,
  });

  final String? currentGrade;
  final String? note;

  factory StudentInfoModel.fromMap(Map<String, dynamic> d) {
    return StudentInfoModel(
      currentGrade: d['currentGrade'],
      note: d['studentNote'],
    );
  }

  Map<String, dynamic>? toMap() => {
    if (currentGrade != null) 'currentGrade': currentGrade,
    if (note != null) 'studentNote': note,
  };

  StudentInfoEntity toEntity() => StudentInfoEntity(
    currentGrade: currentGrade,
    note: note,
  );
}