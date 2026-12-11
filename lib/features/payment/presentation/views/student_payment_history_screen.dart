import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_enums.dart';
import '../../domain/entities/payment_entity.dart';
import '../providers/payment_providers.dart';
import '../widgets/payment_widgets.dart';

class StudentPaymentHistoryScreen extends ConsumerWidget {
  const StudentPaymentHistoryScreen({super.key, required this.studentId});
  final String studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paymentsAsync = ref.watch(studentPaymentsProvider(studentId));

    return Scaffold(
      backgroundColor: kPayBg,
      appBar: paymentAppBar('Lịch sử thanh toán'),
      body: paymentsAsync.when(
        loading: () => const PaymentLoading(),
        error:   (e, _) => PaymentError('$e'),
        data: (payments) {
          if (payments.isEmpty) return const PaymentEmpty(
            icon: Icons.receipt_long_outlined,
            message: 'Chưa có giao dịch nào',
          );

          final totalPaid = payments
              .where((p) => p.isPaid)
              .fold(0.0, (s, p) => s + p.amount);

          return Column(children: [
            _SummaryHeader(totalPaid: totalPaid),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: payments.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _PaymentCard(payment: payments[i]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

// ── Sub-widgets ──────────────────────────────────────────────

class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({required this.totalPaid});
  final double totalPaid;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    color: kPaySurface,
    child: Row(children: [
      const Icon(Icons.account_balance_wallet_outlined,
          color: kPayBlue, size: 20),
      const SizedBox(width: 10),
      const Text('Tổng đã chi',
          style: TextStyle(color: Colors.white54, fontSize: 13)),
      const Spacer(),
      Text(formatVnd(totalPaid), style: const TextStyle(
          color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
    ]),
  );
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.payment});
  final PaymentEntity payment;

  @override
  Widget build(BuildContext context) {
    final isPaid    = payment.isPaid;
    final isPending = payment.status == PaymentStatus.pending;

    final statusColor = isPaid    ? kPayGreen
        : isPending ? kPayAmber
        : Colors.red;
    final statusLabel = isPaid    ? 'Đã thanh toán'
        : isPending ? 'Chờ thanh toán'
        : 'Thất bại';

    return SurfaceCard(
      borderColor: kPayBorder,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(payment.courseTitle ?? 'Khóa học',
                style: const TextStyle(color: Colors.white,
                    fontSize: 13, fontWeight: FontWeight.w600),
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: 8),
          Text(formatVnd(payment.amount), style: const TextStyle(
              color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          StatusBadge(label: statusLabel, color: statusColor),
          const Spacer(),
          Text(DateFormat('dd/MM/yyyy HH:mm').format(payment.createdAt),
              style: const TextStyle(color: Colors.white38, fontSize: 10)),
        ]),
        if (payment.vnpayTransactionNo != null) ...[
          const SizedBox(height: 4),
          Text('Mã GD: ${payment.vnpayTransactionNo}',
              style: const TextStyle(color: Colors.white24, fontSize: 9)),
        ],
      ]),
    );
  }
}
