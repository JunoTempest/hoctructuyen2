// lib/features/payment/presentation/views/student_payment_history_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_enums.dart';
import '../../domain/entities/payment_entity.dart';
import '../providers/payment_provider.dart';

class StudentPaymentHistoryScreen extends ConsumerWidget {
  const StudentPaymentHistoryScreen({super.key, required this.studentId});
  final String studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paymentsAsync = ref.watch(studentPaymentsProvider(studentId));

    return Scaffold(
      backgroundColor: const Color(0xFF0a0f1e),
      appBar: AppBar(
        backgroundColor: const Color(0xFF080e1d),
        title: const Text('Lịch sử thanh toán',
            style: TextStyle(color: Colors.white, fontSize: 16)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: paymentsAsync.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: Color(0xFF3b82f6))),
        error: (e, _) => Center(
            child: Text('Lỗi: $e',
                style: const TextStyle(color: Colors.white54))),
        data: (payments) {
          if (payments.isEmpty) return _empty();
          final totalPaid = payments
              .where((p) => p.isPaid)
              .fold(0.0, (s, p) => s + p.amount);
          return Column(children: [
            Container(
              padding: const EdgeInsets.all(16),
              color: const Color(0xFF1e293b),
              child: Row(children: [
                const Icon(Icons.account_balance_wallet_outlined,
                    color: Color(0xFF3b82f6), size: 20),
                const SizedBox(width: 10),
                const Text('Tổng đã chi',
                    style: TextStyle(color: Colors.white54, fontSize: 13)),
                const Spacer(),
                Text(_fmt(totalPaid),
                    style: const TextStyle(color: Colors.white,
                        fontWeight: FontWeight.w700, fontSize: 16)),
              ]),
            ),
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

  String _fmt(double v) {
    final n = v.toInt();
    return '${n.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ';
  }

  Widget _empty() => const Center(child: Column(mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.receipt_long_outlined, color: Colors.white24, size: 48),
        SizedBox(height: 12),
        Text('Chưa có giao dịch nào',
            style: TextStyle(color: Colors.white38, fontSize: 14)),
      ]));
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.payment});
  final PaymentEntity payment;

  String _fmt(double v) {
    final n = v.toInt();
    return '${n.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ';
  }

  @override
  Widget build(BuildContext context) {
    final isPaid    = payment.isPaid;
    final isPending = payment.status == PaymentStatus.pending;
    final statusColor = isPaid    ? const Color(0xFF16a34a)
        : isPending ? const Color(0xFFF59E0B)
        : Colors.red;
    final statusLabel = isPaid    ? 'Đã thanh toán'
        : isPending ? 'Chờ thanh toán'
        : 'Thất bại';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1e293b),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(payment.courseTitle ?? 'Khóa học',
                style: const TextStyle(color: Colors.white,
                    fontSize: 13, fontWeight: FontWeight.w600),
                maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: 8),
          Text(_fmt(payment.amount),
              style: const TextStyle(color: Colors.white,
                  fontSize: 14, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(statusLabel,
                style: TextStyle(color: statusColor, fontSize: 10,
                    fontWeight: FontWeight.w600)),
          ),
          const Spacer(),
          Text(
            DateFormat('dd/MM/yyyy HH:mm').format(payment.createdAt),
            style: const TextStyle(color: Colors.white38, fontSize: 10),
          ),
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
