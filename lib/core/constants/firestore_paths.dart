/// Tập trung toàn bộ Firestore collection/document paths
abstract class FirestorePaths {
  // ── Top-level collections ─────────────────────────────────
  static const users         = 'users';
  static const courses       = 'courses';
  static const enrollments   = 'enrollments';
  static const sessions      = 'sessions';
  static const bookings      = 'bookings';
  static const schedules     = 'schedules';
  static const bugReports    = 'bug_reports';
  static const chats         = 'chats';
  static const messages      = 'messages';
  static const payments      = 'payments';       // lịch sử thanh toán
  static const teacherPayout = 'teacher_payouts';// thanh toán cho GV
  static const notifications = 'notifications';  // push notification log

  // ── Sub-collections ───────────────────────────────────────
  static String strokes(String sessionId)  => '$sessions/$sessionId/strokes';
  static String presence(String sessionId) => '$sessions/$sessionId/presence';
  static String chatMessages(String chatId)=> '$chats/$chatId/$messages';

  // ── Document paths ────────────────────────────────────────
  static String userDoc(String uid)        => '$users/$uid';
  static String courseDoc(String id)       => '$courses/$id';
  static String enrollmentDoc(String id)   => '$enrollments/$id';
  static String sessionDoc(String id)      => '$sessions/$id';
  static String bookingDoc(String id)      => '$bookings/$id';
  static String scheduleDoc(String id)     => '$schedules/$id';
  static String chatDoc(String id)         => '$chats/$id';
  static String paymentDoc(String id)      => '$payments/$id';
  static String messageDoc(String chatId, String msgId) =>
      '$chats/$chatId/$messages/$msgId';
}
