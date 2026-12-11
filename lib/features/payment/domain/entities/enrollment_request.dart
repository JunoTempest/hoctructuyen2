class EnrollmentRequest {
  const EnrollmentRequest({
    required this.courseId,
    required this.studentId,
    required this.teacherId,
    required this.pricePerCourse,
    required this.totalSessions,
    required this.courseTitle,
    required this.studentName,
    required this.teacherName,
  });

  final String courseId;
  final String studentId;
  final String teacherId;
  final double pricePerCourse;
  final int    totalSessions;
  final String courseTitle;
  final String studentName;
  final String teacherName;
}

class ConfirmPaymentRequest {
  const ConfirmPaymentRequest({
    required this.paymentId,
    required this.enrollmentId,
    required this.studentId,       // ✅ fix: thêm studentId
    required this.courseId,
    required this.teacherId,
    required this.teacherName,
    required this.courseTitle,
    required this.pricePerCourse,
    required this.totalSessions,
    this.vnpayTxnRef,
    this.vnpayTransactionNo,
  });

  final String  paymentId;
  final String  enrollmentId;
  final String  studentId;         // ✅ fix: dùng tại payment_repository_impl.dart:152
  final String  courseId;
  final String  teacherId;
  final String  teacherName;
  final String  courseTitle;
  final double  pricePerCourse;
  final int     totalSessions;
  final String? vnpayTxnRef;
  final String? vnpayTransactionNo;
}

class SessionCompletedRequest {
  const SessionCompletedRequest({
    required this.courseId,
    required this.teacherId,
    required this.completedSessionCount,
    required this.totalSessions,
  });

  final String courseId;
  final String teacherId;
  final int    completedSessionCount;
  final int    totalSessions;
}