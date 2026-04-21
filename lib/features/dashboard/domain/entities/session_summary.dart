// lib/features/dashboard/domain/entities/session_summary.dart

class SessionSummary {
  final String id;
  final String title;
  final String status;
  final DateTime? startTime;
  final String? agoraChannel;

  const SessionSummary({
    required this.id,
    required this.title,
    required this.status,
    this.startTime,
    this.agoraChannel,
  });

  bool get isLive => status == 'ongoing';

  bool get canEnter =>
      startTime != null &&
      DateTime.now().isAfter(startTime!.subtract(const Duration(minutes: 30)));

  String timeUntil() {
    if (startTime == null) return '--';
    final diff = startTime!.difference(DateTime.now());
    if (diff.inDays > 0) return 'Còn ${diff.inDays}d';
    if (diff.inHours > 0) return 'Còn ${diff.inHours}h';
    if (diff.inMinutes > 0) return 'Còn ${diff.inMinutes}p';
    return 'Sắp bắt đầu';
  }
}
