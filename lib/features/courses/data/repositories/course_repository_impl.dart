// lib/features/courses/data/repositories/course_repository_impl.dart
//
// Thêm gửi thông báo thật sau các thao tác quan trọng:
//   - confirmEnrollment  → newEnrollment (giáo viên)
//   - updateCourseStatus → courseApproved (giáo viên)

import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/constants/app_enums.dart';
import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/services/notification_service.dart';
import '../../domain/entities/course_entity.dart';
import '../../domain/entities/course_schedule_entity.dart';
import '../../domain/entities/enrollment_entity.dart';
import '../../domain/repositories/course_repository.dart';
import '../models/course_model.dart';
import '../models/enrollment_model.dart';

class CourseRepositoryImpl implements CourseRepository {
  CourseRepositoryImpl(this._db, this._notif);
  final FirebaseFirestore _db;
  final NotificationService _notif;

  // ── Courses ───────────────────────────────────────────────────

  @override
  Future<List<CourseEntity>> getOpenCourses(
      {String? subject, String? teacherId}) async {
    Query<Map<String, dynamic>> q = _db
        .collection(FirestorePaths.courses)
        .where('status', isEqualTo: 'open');
    if (teacherId != null) q = q.where('teacherId', isEqualTo: teacherId);
    final snap = await q.get();
    var list =
    snap.docs.map((d) => CourseModel.fromFirestore(d).toEntity()).toList();
    if (subject != null) list = list.where((c) => c.subject == subject).toList();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<CourseEntity> getCourse(String courseId) async {
    final doc =
    await _db.collection(FirestorePaths.courses).doc(courseId).get();
    if (!doc.exists) throw Exception('Không tìm thấy khóa học');
    return CourseModel.fromFirestore(doc).toEntity();
  }

  @override
  Future<CourseEntity> createCourse({
    required String teacherId,
    required String title,
    required String description,
    required String subject,
    required int totalSessions,
    required double pricePerCourse,
    required List<CourseScheduleEntry> scheduleEntries,
    required DateTime startDate,
    required int maxStudents,
    String? level,
    String? thumbnailUrl,
  }) async {
    final ref = _db.collection(FirestorePaths.courses).doc();
    final model = CourseModel(
      courseId: ref.id,
      teacherId: teacherId,
      title: title,
      description: description,
      subject: subject,
      totalSessions: totalSessions,
      pricePerCourse: pricePerCourse,
      scheduleEntries: scheduleEntries.map((e) => e.toMap()).toList(),
      startDate: startDate,
      maxStudents: maxStudents,
      enrolledCount: 0,
      status: 'pending',
      createdAt: DateTime.now(),
      level: level,
      thumbnailUrl: thumbnailUrl,
    );
    await ref.set(model.toFirestore());
    return model.toEntity();
  }

  /// Admin duyệt / từ chối khóa học.
  /// Khi duyệt thành công (open): gửi thông báo cho giáo viên VÀ sinh sẵn
  /// đúng N buổi học cố định cho khóa (N = totalSessions, không phụ thuộc
  /// số học sinh đăng ký) — mỗi buổi ban đầu chưa có học sinh nào
  /// (studentIds rỗng), học sinh sẽ được thêm vào khi enroll thành công.
  @override
  Future<void> updateCourseStatus(String courseId, CourseStatus status) async {
    await _db
        .collection(FirestorePaths.courses)
        .doc(courseId)
        .update({'status': status.name});

    if (status == CourseStatus.open) {
      final doc =
      await _db.collection(FirestorePaths.courses).doc(courseId).get();
      if (!doc.exists) return;
      final course = CourseModel.fromFirestore(doc);

      // Chỉ sinh session nếu khóa CHƯA có session nào (tránh sinh lại
      // trùng lặp nếu admin mở/đóng/mở lại khóa nhiều lần).
      final existing = await _db
          .collection(FirestorePaths.sessions)
          .where('courseId', isEqualTo: courseId)
          .limit(1)
          .get();
      if (existing.docs.isEmpty) {
        final entries =
        course.scheduleEntries.map(CourseScheduleEntry.fromMap).toList();
        final sessions = _buildFixedSessions(
          courseId: course.courseId,
          teacherId: course.teacherId,
          teacherName: course.teacherName,
          courseTitle: course.title,
          startDate: course.startDate,
          totalSessions: course.totalSessions,
          scheduleEntries: entries,
        );
        final batch = _db.batch();
        for (final s in sessions) {
          // ID cố định theo (courseId, số thứ tự buổi) — để enrollCourse
          // có thể tx.get() trực tiếp theo doc ref mà không cần query
          // trong transaction (Firestore transaction không hỗ trợ query).
          final sRef = _db
              .collection(FirestorePaths.sessions)
              .doc('${course.courseId}_s${s['sessionNumber']}');
          batch.set(sRef, {...s, 'sessionId': sRef.id});
        }
        await batch.commit();
      }

      await _notif.sendCourseApproved(
        teacherId: course.teacherId,
        courseTitle: course.title,
      );
    }
  }

  @override
  Stream<List<CourseEntity>> watchTeacherCourses(String teacherId) =>
      _db
          .collection(FirestorePaths.courses)
          .where('teacherId', isEqualTo: teacherId)
          .snapshots()
          .map((s) {
        final list = s.docs
            .map((d) => CourseModel.fromFirestore(d).toEntity())
            .toList();
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      });

  @override
  Future<EnrollmentEntity> enrollCourse({
    required String studentId,
    required String courseId,
  }) async {
    // Dùng ID cố định theo (courseId, studentId) thay vì ID ngẫu nhiên.
    // Nhờ vậy Firestore tự đảm bảo MỖI học sinh chỉ có DUY NHẤT 1 document
    // enrollment cho 1 khóa học, dù bấm đăng ký bao nhiêu lần / mạng lag /
    // race condition — không thể sinh ra nhiều bản ghi pending chồng chất
    // làm enrolledCount tăng vượt quá maxStudents thực tế.
    final enrollRef = _db
        .collection(FirestorePaths.enrollments)
        .doc('${courseId}_$studentId');

    // ID các session cố định của khóa (đã sinh sẵn lúc khóa được duyệt
    // mở — xem updateCourseStatus). Không tạo session mới ở đây: nhiều
    // học sinh cùng học chung N buổi này, số buổi KHÔNG cộng dồn theo
    // số học sinh đăng ký.
    List<DocumentReference<Map<String, dynamic>>> sessionRefs(int total) =>
        List.generate(
          total,
              (i) => _db
              .collection(FirestorePaths.sessions)
              .doc('${courseId}_s${i + 1}'),
        );

    final result = await _db.runTransaction((tx) async {
      final courseRef = _db.collection(FirestorePaths.courses).doc(courseId);
      final courseSnap = await tx.get(courseRef);
      if (!courseSnap.exists) throw Exception('Khóa học không tồn tại');
      final course = CourseModel.fromFirestore(courseSnap);

      final existingSnap = await tx.get(enrollRef);
      if (existingSnap.exists) {
        final existing = EnrollmentModel.fromFirestore(existingSnap);
        // Đã thanh toán/đang học/đã hoàn thành rồi → chặn tuyệt đối,
        // không cho mua lại khóa học đã mua thành công.
        if (existing.status == 'confirmed' || existing.status == 'completed') {
          throw Exception('Bạn đã đăng ký và thanh toán khóa học này rồi');
        }
        // status == 'cancelled' → coi như đăng ký lại từ đầu, rơi xuống dưới.
      }

      if (course.enrolledCount >= course.maxStudents) {
        throw Exception('Khóa học đã đầy');
      }
      if (course.status != 'open') {
        throw Exception('Khóa học không còn nhận đăng ký');
      }

      // Đọc trước các session cố định của khóa (phải get() trước khi set/
      // update trong cùng transaction — ràng buộc của Firestore). Đọc
      // tuần tự vì Transaction.get() của Firestore không đảm bảo an toàn
      // khi gọi đồng thời nhiều lần trên cùng 1 transaction.
      final refs = sessionRefs(course.totalSessions);
      final snaps = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final r in refs) {
        snaps.add(await tx.get(r));
      }

      // Không còn trạng thái "chờ thanh toán": đăng ký xong là confirmed
      // ngay.
      final model = EnrollmentModel(
        enrollmentId: enrollRef.id,
        courseId: courseId,
        studentId: studentId,
        status: 'confirmed',
        createdAt: DateTime.now(),
        courseTitle: course.title,
        teacherId: course.teacherId,
        teacherName: course.teacherName,
        totalSessions: course.totalSessions,
        startDate: course.startDate,
        pricePerCourse: course.pricePerCourse,
      );
      tx.set(enrollRef, model.toFirestore());
      tx.update(courseRef, {
        'enrolledCount': FieldValue.increment(1),
        if (course.enrolledCount + 1 >= course.maxStudents) 'status': 'full',
      });

      // Build sẵn 1 lần (chỉ dùng nếu có session bị thiếu — trường hợp
      // khóa được duyệt trước khi có cơ chế sinh session cố định).
      final needsBuild = snaps.any((s) => !s.exists);
      final built = needsBuild
          ? _buildFixedSessions(
        courseId: course.courseId,
        teacherId: course.teacherId,
        teacherName: course.teacherName,
        courseTitle: course.title,
        startDate: course.startDate,
        totalSessions: course.totalSessions,
        scheduleEntries:
        course.scheduleEntries.map(CourseScheduleEntry.fromMap).toList(),
      )
          : const <Map<String, dynamic>>[];

      // Thêm học sinh vào TẤT CẢ buổi chưa diễn ra của khóa (số buổi cố
      // định, không tạo thêm). Nếu vì lý do gì đó session chưa tồn tại
      // (khóa được duyệt từ trước khi có cơ chế này) thì tạo bù để học
      // sinh không bị thiếu buổi học.
      for (var i = 0; i < refs.length; i++) {
        final snap = snaps[i];
        if (snap.exists) {
          tx.update(refs[i], {
            'studentIds': FieldValue.arrayUnion([studentId]),
          });
        } else if (i < built.length) {
          tx.set(refs[i], {
            ...built[i],
            'sessionId': refs[i].id,
            'studentIds': [studentId],
          });
        }
      }

      return (
      enrollment: model.toEntity(),
      teacherId: course.teacherId,
      studentName: model.studentName ?? 'Học sinh',
      courseTitle: course.title,
      );
    });

    await _notif.sendNewEnrollment(
      teacherId: result.teacherId,
      studentName: result.studentName,
      courseTitle: result.courseTitle,
    );

    return result.enrollment;
  }

  /// Giữ lại để tương thích với màn hình thanh toán (PaymentScreen) nếu nó
  /// vẫn gọi hàm này sau khi enroll. Từ enrollCourse() mới, enrollment đã
  /// là 'confirmed' và đã có sessions ngay khi tạo, nên ở đây CHỈ trả về
  /// trạng thái hiện tại — không tạo lại sessions để tránh trùng lặp.
  @override
  Future<EnrollmentEntity> confirmEnrollment(String enrollmentId) async {
    final snap =
    await _db.collection(FirestorePaths.enrollments).doc(enrollmentId).get();
    if (!snap.exists) throw Exception('Enrollment không tồn tại');
    return EnrollmentModel.fromFirestore(snap).toEntity();
  }

  @override
  Future<EnrollmentEntity> cancelEnrollment(String enrollmentId) async {
    return _db.runTransaction((tx) async {
      final enrollRef =
      _db.collection(FirestorePaths.enrollments).doc(enrollmentId);
      final snap = await tx.get(enrollRef);
      if (!snap.exists) throw Exception('Enrollment không tồn tại');
      final enrollment = EnrollmentModel.fromFirestore(snap);

      // Không cho huỷ nếu đã hoàn thành hoặc đã huỷ trước đó.
      if (enrollment.status == 'completed' || enrollment.status == 'cancelled') {
        return enrollment.toEntity();
      }

      // Gỡ học sinh khỏi danh sách studentIds của TỪNG buổi học cố định
      // của khóa (chỉ đọc, chưa cập nhật — đọc phải xong trước khi
      // set/update trong cùng transaction).
      final total = enrollment.totalSessions ?? 0;
      final refs = List.generate(
        total,
            (i) => _db
            .collection(FirestorePaths.sessions)
            .doc('${enrollment.courseId}_s${i + 1}'),
      );
      final snaps = <DocumentSnapshot<Map<String, dynamic>>>[];
      for (final r in refs) {
        snaps.add(await tx.get(r));
      }

      tx.update(enrollRef, {'status': 'cancelled'});
      tx.update(
        _db.collection(FirestorePaths.courses).doc(enrollment.courseId),
        {'enrolledCount': FieldValue.increment(-1), 'status': 'open'},
      );

      for (var i = 0; i < refs.length; i++) {
        if (!snaps[i].exists) continue;
        final data = snaps[i].data();
        // Chỉ gỡ khỏi buổi CHƯA diễn ra — buổi đã completed/ongoing thì
        // giữ nguyên lịch sử (học sinh đã thực sự tham gia buổi đó rồi).
        if (data?['status'] == 'completed' || data?['status'] == 'ongoing') {
          continue;
        }
        tx.update(refs[i], {
          'studentIds': FieldValue.arrayRemove([enrollment.studentId]),
        });
      }

      return enrollment.toEntity().copyWithStatus(EnrollmentStatus.cancelled);
    });
  }

  @override
  Stream<List<EnrollmentEntity>> watchStudentEnrollments(String studentId) =>
      _db
          .collection(FirestorePaths.enrollments)
          .where('studentId', isEqualTo: studentId)
          .where('status', whereIn: ['confirmed', 'completed', 'cancelled'])
          .snapshots()
          .map((s) {
        final list = s.docs
            .map((d) => EnrollmentModel.fromFirestore(d).toEntity())
            .toList();
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return list;
      });

  @override
  Stream<List<EnrollmentEntity>> watchCourseEnrollments(String courseId) =>
      _db
          .collection(FirestorePaths.enrollments)
          .where('courseId', isEqualTo: courseId)
          .snapshots()
          .map((s) => s.docs
          .map((d) => EnrollmentModel.fromFirestore(d).toEntity())
          .toList());

  @override
  Future<EnrollmentEntity?> getMyEnrollment({
    required String studentId,
    required String courseId,
  }) async {
    // Đọc trực tiếp document theo ID cố định (courseId_studentId) thay vì
    // query + limit(1) không có orderBy — tránh nhận nhầm bản ghi khi có
    // nhiều document trùng studentId/courseId từ trước (dữ liệu cũ).
    final snap = await _db
        .collection(FirestorePaths.enrollments)
        .doc('${courseId}_$studentId')
        .get();
    if (!snap.exists) return null;
    return EnrollmentModel.fromFirestore(snap).toEntity();
  }

  // ── Private ───────────────────────────────────────────────────

  /// Sinh ĐÚNG [totalSessions] buổi học cố định cho 1 khóa học — không
  /// phụ thuộc số học sinh đăng ký. Mỗi buổi do nhiều học sinh cùng
  /// tham gia (studentIds là danh sách, được thêm dần khi có người
  /// enroll — xem enrollCourse).
  List<Map<String, dynamic>> _buildFixedSessions({
    required String courseId,
    required String teacherId,
    required String? teacherName,
    required String? courseTitle,
    required DateTime startDate,
    required int totalSessions,
    required List<CourseScheduleEntry> scheduleEntries,
  }) {
    final sessions = <Map<String, dynamic>>[];
    if (scheduleEntries.isEmpty) return sessions;
    final sorted = List<CourseScheduleEntry>.from(scheduleEntries)
      ..sort((a, b) => a.dayOfWeek.compareTo(b.dayOfWeek));
    var currentDate = startDate;
    var count = 0;
    while (count < totalSessions) {
      for (final entry in sorted) {
        if (count >= totalSessions) break;
        var date = currentDate;
        while (date.weekday != entry.dayOfWeek) {
          date = date.add(const Duration(days: 1));
        }
        final start = DateTime(
            date.year, date.month, date.day, entry.hour, entry.minute);
        final end = start.add(Duration(minutes: entry.durationMinutes));
        sessions.add({
          'bookingId': courseId,
          'courseId': courseId,
          'teacherId': teacherId,
          // Danh sách học sinh tham gia buổi này — chung cho cả lớp,
          // được cập nhật bằng arrayUnion/arrayRemove khi enroll/cancel.
          'studentIds': <String>[],
          'agoraChannel':
          'course_${courseId.substring(0, 6)}_${count + 1}',
          'startTime': Timestamp.fromDate(start),
          'endTime': Timestamp.fromDate(end),
          'status': 'scheduled',
          'teacherName': teacherName,
          'subjectName': courseTitle,
          'sessionNumber': count + 1,
          'totalSessions': totalSessions,
          'type': 'course',
          'createdAt': FieldValue.serverTimestamp(),
        });
        count++;
      }
      currentDate = currentDate.add(const Duration(days: 7));
    }
    return sessions;
  }
}

extension EnrollmentEntityX on EnrollmentEntity {
  EnrollmentEntity copyWithStatus(EnrollmentStatus s) => EnrollmentEntity(
    enrollmentId: enrollmentId,
    courseId: courseId,
    studentId: studentId,
    status: s,
    createdAt: createdAt,
    courseTitle: courseTitle,
    teacherName: teacherName,
    teacherId: teacherId,
    studentName: studentName,
    totalSessions: totalSessions,
    completedSessions: completedSessions,
    startDate: startDate,
    pricePerCourse: pricePerCourse,
  );
}