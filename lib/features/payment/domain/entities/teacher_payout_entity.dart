// lib/features/payment/domain/entities/teacher_payout_entity.dart

/// Lương GV theo milestone 3 đợt
/// Đợt 1: sau buổi 1       → 20% teacherRevenue
/// Đợt 2: sau 50% số buổi  → 40% teacherRevenue
/// Đợt 3: sau buổi cuối    → 40% teacherRevenue
class TeacherPayoutEntity {
  const TeacherPayoutEntity({
    required this.payoutId,
    required this.teacherId,
    required this.courseId,
    required this.enrollmentId,
    required this.milestone,
    required this.amount,
    required this.status,
    required this.dueAfterSession,
    required this.totalSessions,
    required this.createdAt,
    this.courseTitle,
    this.teacherName,
    this.paidAt,
    this.note,
  });

  final String payoutId;
  final String teacherId;
  final String courseId;
  final String enrollmentId;
  final int    milestone;       // 1, 2, hoặc 3
  final double amount;
  final PayoutStatus status;
  final int    dueAfterSession; // trigger sau buổi thứ mấy
  final int    totalSessions;
  final DateTime createdAt;
  final String? courseTitle;
  final String? teacherName;
  final DateTime? paidAt;
  final String? note;

  bool get isPending => status == PayoutStatus.pending;
  bool get isPaid    => status == PayoutStatus.paid;

  String get milestoneLabel => switch (milestone) {
    1 => 'Đợt 1 (sau buổi 1)',
    2 => 'Đợt 2 (sau 50% khóa)',
    3 => 'Đợt 3 (hoàn thành)',
    _ => 'Đợt $milestone',
  };

  String get formattedAmount {
    final n = amount.toInt();
    return '${n.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ';
  }
}

enum PayoutStatus { pending, paid, cancelled }

extension PayoutStatusX on PayoutStatus {
  String get value => switch (this) {
    PayoutStatus.pending   => 'pending',
    PayoutStatus.paid      => 'paid',
    PayoutStatus.cancelled => 'cancelled',
  };
  String get label => switch (this) {
    PayoutStatus.pending   => 'Chờ thanh toán',
    PayoutStatus.paid      => 'Đã trả',
    PayoutStatus.cancelled => 'Đã huỷ',
  };
  static PayoutStatus fromString(String s) => switch (s) {
    'paid'      => PayoutStatus.paid,
    'cancelled' => PayoutStatus.cancelled,
    _           => PayoutStatus.pending,
  };
}
