import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/teacher_payout_entity.dart';
import '../providers/payment_providers.dart';
import '../widgets/payment_widgets.dart';

class TeacherPayoutScreen extends ConsumerWidget {
  const TeacherPayoutScreen({super.key, required this.teacherId});
  final String teacherId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payoutsAsync = ref.watch(teacherPayoutsProvider(teacherId));

    return Scaffold(
      backgroundColor: kPayBg,
      appBar: paymentAppBar('Thu nhập của tôi'),
      body: payoutsAsync.when(
        loading: () => const PaymentLoading(),
        error:   (e, _) => PaymentError('$e'),
        data: (payouts) {
          if (payouts.isEmpty) return const PaymentEmpty(
            icon:     Icons.account_balance_wallet_outlined,
            message:  'Chưa có dữ liệu thu nhập',
            subtitle: 'Hoàn thành buổi dạy để nhận lương',
          );

          final totalEarned  = payouts
              .where((p) => p.isPaid)
              .fold(0.0, (s, p) => s + p.amount);
          final totalPending = payouts
              .where((p) => p.isPending || p.isReady)
              .fold(0.0, (s, p) => s + p.amount);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(children: [
                Expanded(child: _SummaryCard(
                  label: 'Đã nhận', amount: totalEarned,
                  color: kPayGreen, icon: Icons.check_circle_outline,
                )),
                const SizedBox(width: 12),
                Expanded(child: _SummaryCard(
                  label: 'Chờ nhận', amount: totalPending,
                  color: kPayAmber, icon: Icons.schedule,
                )),
              ]),
              const SizedBox(height: 20),
              const Text('Chi tiết từng đợt', style: TextStyle(
                  color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),
              ..._groupByCourse(payouts).entries.map((e) => _CoursePayoutCard(
                courseTitle: e.value.first.courseTitle ?? e.key,
                payouts: e.value,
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
}

// ── Sub-widgets ──────────────────────────────────────────────

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label, required this.amount,
    required this.color, required this.icon,
  });
  final String label;
  final double amount;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: kPaySurface,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: color.withValues(alpha: 0.3)),
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(
            color: color, fontSize: 11, fontWeight: FontWeight.w600)),
      ]),
      const SizedBox(height: 8),
      Text(formatVnd(amount), style: const TextStyle(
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
        color: kPaySurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kPayBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(courseTitle, style: const TextStyle(
            color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text('${sorted.first.totalSessions} buổi',
            style: const TextStyle(color: Colors.white38, fontSize: 10)),
        const Divider(color: kPayBorder, height: 16),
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
    final isReady = payout.isReady;
    final color = isPaid  ? kPayGreen
        : isReady ? kPayBlue
        : Colors.white38;
    final icon  = isPaid  ? Icons.check_circle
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
        StatusBadge(label: statusText, color: color),
      ]),
    );
  }
}
