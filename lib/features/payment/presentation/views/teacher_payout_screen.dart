// lib/features/payment/presentation/views/teacher_payout_screen.dart
// Màn hình GV xem lịch sử lương theo milestone

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/teacher_payout_entity.dart';
import '../providers/payment_provider.dart';

class TeacherPayoutScreen extends ConsumerWidget {
  const TeacherPayoutScreen({super.key, required this.teacherId});
  final String teacherId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payoutsAsync = ref.watch(teacherPayoutsProvider(teacherId));

    return Scaffold(
      backgroundColor: const Color(0xFF0a0f1e),
      appBar: AppBar(
        backgroundColor: const Color(0xFF080e1d),
        title: const Text('Thu nhập của tôi',
            style: TextStyle(color: Colors.white, fontSize: 16)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: payoutsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: Color(0xFF3b82f6))),
        error: (e, _) => Center(child: Text('Lỗi: $e', style: const TextStyle(color: Colors.white54))),
        data: (payouts) {
          if (payouts.isEmpty) return _empty();
          // Tính tổng
          final totalEarned = payouts
              .where((p) => p.isPaid)
              .fold(0.0, (sum, p) => sum + p.amount);
          final totalPending = payouts
              .where((p) => p.status == PayoutStatus.pending || p.status.value == 'ready')
              .fold(0.0, (sum, p) => sum + p.amount);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Summary cards
              Row(children: [
                Expanded(child: _SummaryCard(
                  label: 'Đã nhận',
                  amount: totalEarned,
                  color: const Color(0xFF16a34a),
                  icon: Icons.check_circle_outline,
                )),
                const SizedBox(width: 12),
                Expanded(child: _SummaryCard(
                  label: 'Chờ nhận',
                  amount: totalPending,
                  color: const Color(0xFFF59E0B),
                  icon: Icons.schedule,
                )),
              ]),
              const SizedBox(height: 20),
              const Text('Chi tiết từng đợt',
                  style: TextStyle(color: Colors.white70, fontSize: 13,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              // Group by courseId
              ..._groupByCourse(payouts).entries.map((entry) =>
                  _CoursePayoutCard(
                    courseTitle: entry.value.first.courseTitle ?? entry.key,
                    payouts: entry.value,
                  )),
            ],
          );
        },
      ),
    );
  }

  Map<String, List<TeacherPayoutEntity>> _groupByCourse(
      List<TeacherPayoutEntity> payouts) {
    final map = <String, List<TeacherPayoutEntity>>{};
    for (final p in payouts) {
      (map[p.courseId] ??= []).add(p);
    }
    return map;
  }

  Widget _empty() => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.account_balance_wallet_outlined,
        color: Colors.white24, size: 48),
    const SizedBox(height: 12),
    const Text('Chưa có dữ liệu thu nhập',
        style: TextStyle(color: Colors.white38, fontSize: 14)),
    const SizedBox(height: 4),
    const Text('Hoàn thành buổi dạy để nhận lương',
        style: TextStyle(color: Colors.white24, fontSize: 11)),
  ]));
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label, required this.amount,
    required this.color, required this.icon});
  final String label; final double amount;
  final Color color; final IconData icon;

  String _fmt(double v) {
    final n = v.toInt();
    return '${n.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ';
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFF1e293b),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withValues(alpha: 0.3)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: color, fontSize: 11,
            fontWeight: FontWeight.w600)),
      ]),
      const SizedBox(height: 8),
      Text(_fmt(amount), style: const TextStyle(
          color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
    ]),
  );
}

class _CoursePayoutCard extends StatelessWidget {
  const _CoursePayoutCard({required this.courseTitle, required this.payouts});
  final String courseTitle;
  final List<TeacherPayoutEntity> payouts;

  @override
  Widget build(BuildContext context) {
    final sorted = [...payouts]..sort((a, b) => a.milestone.compareTo(b.milestone));
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1e293b),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(courseTitle, style: const TextStyle(
            color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text('${sorted.first.totalSessions} buổi',
            style: const TextStyle(color: Colors.white38, fontSize: 10)),
        const Divider(color: Color(0xFF334155), height: 16),
        ...sorted.map((p) => _MilestoneRow(payout: p)),
      ]),
    );
  }
}

class _MilestoneRow extends StatelessWidget {
  const _MilestoneRow({required this.payout});
  final TeacherPayoutEntity payout;

  @override
  Widget build(BuildContext context) {
    final isPaid  = payout.isPaid;
    final isReady = payout.status.value == 'ready';
    final color = isPaid  ? const Color(0xFF16a34a)
        : isReady ? const Color(0xFF3b82f6)
        : Colors.white38;
    final icon = isPaid  ? Icons.check_circle
        : isReady ? Icons.pending_actions
        : Icons.lock_clock;
    final statusText = isPaid  ? 'Đã nhận'
        : isReady ? 'Đang xử lý'
        : 'Sau buổi ${payout.dueAfterSession}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 8),
        Expanded(child: Text(payout.milestoneLabel,
            style: const TextStyle(color: Colors.white70, fontSize: 12))),
        Text(payout.formattedAmount,
            style: TextStyle(color: color, fontSize: 12,
                fontWeight: FontWeight.w700)),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(statusText,
              style: TextStyle(color: color, fontSize: 9,
                  fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}
