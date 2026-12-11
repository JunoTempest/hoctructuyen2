import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/di/firebase_providers.dart';
import '../../domain/entities/teacher_payout_entity.dart';
import '../providers/payment_providers.dart';
import '../view_models/payment_view_model.dart';
import '../widgets/payment_widgets.dart';

// ── Bank → VietQR code mapping ───────────────────────────────

const _kBankCodes = {
  'Vietcombank': '970436',
  'Techcombank': '970407',
  'BIDV':        '970418',
  'Agribank':    '970405',
  'VPBank':      '970432',
  'TPBank':      '970423',
  'ACB':         '970416',
  'MB Bank':     '970422',
  'SHB':         '970443',
  'HDBank':      '970437',
  'VietinBank':  '970415',
  'Sacombank':   '970403',
  'VIB':         '970441',
  'OCB':         '970448',
  'SeABank':     '970440',
};

String _vietQrUrl({
  required String bankCode,
  required String accountNo,
  required String accountName,
  required double amount,
  required String description,
}) =>
    'https://img.vietqr.io/image/$bankCode-$accountNo-compact2.png'
    '?amount=${amount.toInt()}'
    '&addInfo=${Uri.encodeComponent(description)}'
    '&accountName=${Uri.encodeComponent(accountName.toUpperCase())}';

// ── Screen ────────────────────────────────────────────────────

class AdminPayoutScreen extends ConsumerWidget {
  const AdminPayoutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payoutsAsync = ref.watch(pendingPayoutsProvider);

    return Scaffold(
      backgroundColor: kPayBg,
      appBar: paymentAppBar('Thanh toán lương GV'),
      body: payoutsAsync.when(
        loading: () => const PaymentLoading(),
        error:   (e, _) => PaymentError('$e'),
        data: (payouts) {
          if (payouts.isEmpty) return const PaymentEmpty(
            icon:     Icons.check_circle_outline,
            message:  'Không có khoản nào cần chuyển',
            subtitle: 'Tất cả đã được thanh toán',
          );

          final total = payouts.fold(0.0, (s, p) => s + p.amount);

          return Column(children: [
            _SummaryHeader(count: payouts.length, total: total),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: payouts.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _PayoutCard(
                  payout: payouts[i],
                  onTap:  () => _showPayoutDialog(context, ref, payouts[i]),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }

  Future<void> _showPayoutDialog(
      BuildContext context, WidgetRef ref, TeacherPayoutEntity payout) async {
    final userSnap = await ref
        .read(firebaseFirestoreProvider)
        .collection(FirestorePaths.users)
        .doc(payout.teacherId)
        .get();

    final d           = userSnap.data() ?? {};
    final bankName    = d['bankName']          as String? ?? '';
    final accountNo   = d['bankAccountNumber'] as String? ?? '';
    final accountName = d['bankAccountName']   as String? ?? '';
    final bankCode    = _kBankCodes[bankName]  ?? '';

    if (!context.mounted) return;

    final noteCtrl  = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _PayoutDialog(
        payout:      payout,
        bankName:    bankName,
        accountNo:   accountNo,
        accountName: accountName,
        bankCode:    bankCode,
        noteCtrl:    noteCtrl,
      ),
    );

    if (confirmed != true || !context.mounted) return;

    final note = noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim();
    final ok   = await ref
        .read(paymentViewModelProvider.notifier)
        .markPayoutPaid(payout.payoutId, note: note);

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok ? 'Đã xác nhận thanh toán' : 'Lỗi, thử lại sau'),
        backgroundColor: ok ? kPayGreen : Colors.red,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }
}

// ── Summary header ────────────────────────────────────────────

class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({required this.count, required this.total});
  final int count;
  final double total;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    color: kPaySurface,
    child: Row(children: [
      const Icon(Icons.account_balance_outlined, color: kPayBlue, size: 20),
      const SizedBox(width: 10),
      Expanded(child: Text('$count khoản cần chuyển',
          style: const TextStyle(color: Colors.white70, fontSize: 13))),
      Text(formatVnd(total), style: const TextStyle(
          color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
    ]),
  );
}

// ── Payout list card ─────────────────────────────────────────

class _PayoutCard extends StatelessWidget {
  const _PayoutCard({required this.payout, required this.onTap});
  final TeacherPayoutEntity payout;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: kPaySurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kPayBlue.withValues(alpha: 0.35)),
      ),
      child: Row(children: [
        Container(
          width: 42, height: 42,
          decoration: BoxDecoration(
            color: kPayBlue.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.person_outline, color: kPayBlue, size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(payout.teacherName ?? 'GV', style: const TextStyle(
              color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
          Text(payout.courseTitle ?? payout.courseId,
              style: const TextStyle(color: Colors.white54, fontSize: 10),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Wrap(spacing: 4, children: [
            StatusBadge(label: payout.milestoneLabel, color: const Color(0xFF7c3aed)),
            StatusBadge(label: payout.formattedAmount, color: kPayGreen),
          ]),
        ])),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: kPayBlue,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.qr_code, color: Colors.white, size: 14),
            SizedBox(width: 4),
            Text('Xem QR', style: TextStyle(
                color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
    ),
  );
}

// ── Payout dialog ─────────────────────────────────────────────

class _PayoutDialog extends StatelessWidget {
  const _PayoutDialog({
    required this.payout,
    required this.bankName,
    required this.accountNo,
    required this.accountName,
    required this.bankCode,
    required this.noteCtrl,
  });

  final TeacherPayoutEntity payout;
  final String bankName, accountNo, accountName, bankCode;
  final TextEditingController noteCtrl;

  String get _description =>
      'LuongGV ${payout.milestone} '
      '${(payout.courseTitle ?? payout.courseId).replaceAll(' ', '')}';

  String? get _qrUrl => bankCode.isNotEmpty && accountNo.isNotEmpty
      ? _vietQrUrl(
          bankCode:    bankCode,
          accountNo:   accountNo,
          accountName: accountName,
          amount:      payout.amount,
          description: _description,
        )
      : null;

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: kPaySurface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
    title: const Text('Chuyển khoản lương GV',
        style: TextStyle(color: Colors.white, fontSize: 15)),
    content: SingleChildScrollView(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        InfoRow('Giáo viên',
            accountName.isNotEmpty ? accountName : payout.teacherName ?? ''),
        InfoRow('Khóa học', payout.courseTitle ?? payout.courseId, maxLines: 2),
        InfoRow('Đợt thanh toán', payout.milestoneLabel),
        InfoRow('Số tiền', payout.formattedAmount, highlight: true),
        if (bankName.isNotEmpty)    InfoRow('Ngân hàng', bankName),
        if (accountNo.isNotEmpty)   InfoRow('Số TK', accountNo, copyable: true),
        if (accountName.isNotEmpty) InfoRow('Chủ TK', accountName),
        InfoRow('Nội dung CK', _description, copyable: true),
        const SizedBox(height: 16),
        const Divider(color: kPayBorder),
        const SizedBox(height: 8),
        if (_qrUrl != null) _VietQrImage(qrUrl: _qrUrl!)
        else _NoBankWarning(),
        const SizedBox(height: 14),
        _NoteField(controller: noteCtrl),
        const SizedBox(height: 4),
      ]),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Huỷ', style: TextStyle(color: Color(0xFF94a3b8))),
      ),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: kPayGreen,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Đã chuyển khoản'),
      ),
    ],
  );
}

class _VietQrImage extends StatelessWidget {
  const _VietQrImage({required this.qrUrl});
  final String qrUrl;

  @override
  Widget build(BuildContext context) => Column(children: [
    const Text('Quét QR để chuyển khoản nhanh',
        style: TextStyle(color: Colors.white60, fontSize: 11)),
    const SizedBox(height: 10),
    ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        qrUrl,
        width: 240, height: 240, fit: BoxFit.contain,
        loadingBuilder: (_, child, prog) => prog == null
            ? child
            : const SizedBox(width: 240, height: 240,
                child: Center(child: CircularProgressIndicator(
                    color: kPayBlue, strokeWidth: 2))),
        errorBuilder: (_, __, ___) => Container(
          width: 240, height: 72,
          decoration: BoxDecoration(
            color: const Color(0xFF0f172a),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: kPayBorder),
          ),
          child: const Center(child: Text(
              'Không tải được QR\nKiểm tra thông tin ngân hàng GV',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white38, fontSize: 11))),
        ),
      ),
    ),
    const SizedBox(height: 6),
    Text('Hỗ trợ: ${_kBankCodes.keys.take(6).join(' • ')}...',
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.white24, fontSize: 9)),
  ]);
}

class _NoBankWarning extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFF0f172a),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Colors.orange.withValues(alpha: 0.4)),
    ),
    child: const Row(children: [
      Icon(Icons.warning_amber_outlined, color: Colors.orange, size: 16),
      SizedBox(width: 8),
      Expanded(child: Text('GV chưa cập nhật thông tin ngân hàng',
          style: TextStyle(color: Colors.orange, fontSize: 11))),
    ]),
  );
}

class _NoteField extends StatelessWidget {
  const _NoteField({required this.controller});
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    style: const TextStyle(color: Colors.white, fontSize: 12),
    decoration: const InputDecoration(
      hintText: 'Ghi chú (tuỳ chọn)',
      hintStyle: TextStyle(color: Colors.white38, fontSize: 12),
      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      enabledBorder: OutlineInputBorder(
          borderSide: BorderSide(color: kPayBorder)),
      focusedBorder: OutlineInputBorder(
          borderSide: BorderSide(color: kPayBlue)),
    ),
  );
}
