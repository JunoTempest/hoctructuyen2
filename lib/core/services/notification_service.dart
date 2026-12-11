// lib/core/services/notification_service.dart
//
// Service thuần ghi thông báo vào Firestore.
// Không phụ thuộc Flutter hay Riverpod — chỉ cần FirebaseFirestore.

import 'package:cloud_firestore/cloud_firestore.dart';
import '../constants/firestore_paths.dart';

/// Toàn bộ loại thông báo trong hệ thống.
/// Giá trị .name phải khớp với switch trong notif_tile.dart.
enum NotificationType {
  accountActivated,   // Tài khoản GV được admin duyệt
  courseApproved,     // Khóa học được admin duyệt
  classReminder,      // Nhắc nhở buổi học sắp tới
  studentAbsent,      // Học sinh vắng mặt (→ GV)
  absenceApproval,    // Kết quả đơn xin nghỉ (→ HS)
  newEnrollment,      // Có HS đăng ký khóa (→ GV)
  paymentReceived,    // Thanh toán thành công (→ HS)
  newAbsenceRequest,  // HS gửi đơn xin nghỉ (→ GV)
}

class NotificationService {
  const NotificationService(this._db);
  final FirebaseFirestore _db;

  // ─── 1. Tài khoản giáo viên được kích hoạt ──────────────────
  Future<void> sendAccountActivated({required String teacherId}) =>
      _write(
        userId: teacherId,
        type:   NotificationType.accountActivated,
        title:  'Tài khoản đã được kích hoạt',
        body:   'Chúc mừng! Tài khoản gia sư của bạn đã được admin xét duyệt. '
                'Bạn có thể tạo khóa học ngay bây giờ.',
      );

  // ─── 2. Khóa học được admin duyệt ───────────────────────────
  Future<void> sendCourseApproved({
    required String teacherId,
    required String courseTitle,
  }) =>
      _write(
        userId: teacherId,
        type:   NotificationType.courseApproved,
        title:  'Khóa học đã được duyệt',
        body:   'Khóa học "$courseTitle" đã được admin phê duyệt '
                'và hiện đang mở cho học sinh đăng ký.',
      );

  // ─── 3. Nhắc nhở buổi học sắp tới ──────────────────────────
  Future<void> sendClassReminder({
    required String userId,
    required String courseTitle,
    required DateTime startTime,
  }) =>
      _write(
        userId: userId,
        type:   NotificationType.classReminder,
        title:  'Nhắc nhở buổi học',
        body:   'Bạn có buổi học "$courseTitle" lúc ${_formatTime(startTime)}. '
                'Hãy chuẩn bị sẵn sàng!',
      );

  // ─── 4. Học sinh vắng mặt → gửi cho giáo viên ──────────────
  Future<void> sendStudentAbsent({
    required String teacherId,
    required String studentName,
    required String courseTitle,
  }) =>
      _write(
        userId: teacherId,
        type:   NotificationType.studentAbsent,
        title:  'Học sinh vắng mặt',
        body:   '$studentName đã không tham gia buổi học "$courseTitle". '
                'Vui lòng liên hệ để xác nhận.',
      );

  // ─── 5. Kết quả đơn xin nghỉ → gửi cho học sinh ────────────
  Future<void> sendAbsenceApproval({
    required String studentId,
    required String courseTitle,
    required bool   approved,
  }) {
    final status = approved ? 'đã được chấp nhận' : 'đã bị từ chối';
    return _write(
      userId: studentId,
      type:   NotificationType.absenceApproval,
      title:  approved ? 'Đơn xin nghỉ được duyệt' : 'Đơn xin nghỉ bị từ chối',
      body:   'Đơn xin nghỉ học của bạn trong khóa "$courseTitle" $status.',
    );
  }

  // ─── 6. Có học sinh đăng ký khóa → gửi cho giáo viên ───────
  Future<void> sendNewEnrollment({
    required String teacherId,
    required String studentName,
    required String courseTitle,
  }) =>
      _write(
        userId: teacherId,
        type:   NotificationType.newEnrollment,
        title:  'Học sinh mới đăng ký',
        body:   '$studentName vừa đăng ký khóa học "$courseTitle" của bạn.',
      );

  // ─── 7. Thanh toán thành công → gửi cho học sinh ────────────
  Future<void> sendPaymentReceived({
    required String studentId,
    required String courseTitle,
    required double amount,
  }) =>
      _write(
        userId: studentId,
        type:   NotificationType.paymentReceived,
        title:  'Thanh toán thành công',
        body:   'Bạn đã thanh toán ${_formatCurrency(amount)} '
                'cho khóa học "$courseTitle". Chúc bạn học tốt!',
      );

  // ─── 8. HS gửi đơn xin nghỉ → gửi cho giáo viên ────────────
  Future<void> sendNewAbsenceRequest({
    required String teacherId,
    required String studentName,
    required String courseTitle,
  }) =>
      _write(
        userId: teacherId,
        type:   NotificationType.newAbsenceRequest,
        title:  'Đơn xin nghỉ mới',
        body:   '$studentName đã gửi đơn xin nghỉ học '
                'trong khóa "$courseTitle". Vui lòng xem xét.',
      );

  // ─── Batch helper ────────────────────────────────────────────
  /// Gửi nhắc nhở cho cả giáo viên lẫn học sinh của 1 buổi.
  Future<void> sendClassReminderToAll({
    required String   teacherId,
    required String   studentId,
    required String   courseTitle,
    required DateTime startTime,
  }) =>
      Future.wait([
        sendClassReminder(userId: teacherId, courseTitle: courseTitle, startTime: startTime),
        sendClassReminder(userId: studentId, courseTitle: courseTitle, startTime: startTime),
      ]);

  // ─── Internal ────────────────────────────────────────────────
  Future<void> _write({
    required String           userId,
    required NotificationType type,
    required String           title,
    required String           body,
  }) =>
      _db.collection(FirestorePaths.notifications).add({
        'userId':    userId,
        'type':      type.name,   // e.g. "newAbsenceRequest"
        'title':     title,
        'body':      body,
        'read':      false,
        'createdAt': FieldValue.serverTimestamp(),
      });

  static String _formatTime(DateTime dt) {
    final h  = dt.hour.toString().padLeft(2, '0');
    final m  = dt.minute.toString().padLeft(2, '0');
    final d  = dt.day.toString().padLeft(2, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    return '$h:$m ngày $d/$mo';
  }

  static String _formatCurrency(double amount) {
    final s = amount.toStringAsFixed(0);
    final result = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) result.write('.');
      result.write(s[i]);
    }
    return '${result}₫';
  }
}
