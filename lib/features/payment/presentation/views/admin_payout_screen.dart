// lib/features/payment/presentation/views/admin_payout_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/firestore_paths.dart';
import '../../../../core/di/firebase_providers.dart';
import '../../domain/entities/teacher_payout_entity.dart';
import '../providers/payment_provider.dart';

// Mapping tên ngân hàng → bank code VietQR
const _bankCodes = {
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
}) {
  final desc = Uri.encodeComponent(description);
  final name = Uri.encodeComponent(accountName.toUpperCase());
  return 'https://img.vietqr.io/image/$bankCode-$accountNo-compact2.png'
      '?amount=${amount.toInt()}'
      '&addInfo=$desc'
      '&accountName=$name';
}

String _fmt(double v) {
  final n = v.toInt();
  return '${n.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.')}đ';
}

class AdminPayoutScreen extends ConsumerWidget {
  const AdminPayoutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payoutsAsync = ref.watch(pendingPayoutsProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF0a0f1e),
      appBar: AppBar(
        backgroundColor: const Color(0xFF080e1d),
        title: const Text('Thanh toán lương GV',
            style: TextStyle(color: Colors.white, fontSize: 16)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: payoutsAsync.when(
        loading: () => const Center(
            child: CircularProgressIndicator(color: Color(0xFF3b82f6))),
        error: (e, _) => Center(
            child: Text('Lỗi: $e',
                style: const TextStyle(color: Colors.white54))),
        data: (payouts) {
          if (payouts.isEmpty) return _empty();
          final total = payouts.fold(0.0, (sum, p) => sum + p.amount);
          return Column(children: [
            // Summary header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: const Color(0xFF1e293b),
              child: Row(children: [
                const Icon(Icons.account_balance_outlined,
                    color: Color(0xFF3b82f6), size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text('${payouts.length} khoản cần chuyển',
                    style: const TextStyle(color: Colors.white70, fontSize: 13))),
                Text(_fmt(total),
                    style: const TextStyle(color: Colors.white,
                        fontWeight: FontWeight.w700, fontSize: 16)),
              ]),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: payouts.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _PayoutCard(
                  payout: payouts[i],
                  onTap: () => _showPayoutDialog(context, ref, payouts[i]),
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
    // Lấy thông tin ngân hàng GV
    final userSnap = await ref
        .read(firebaseFirestoreProvider)
        .collection(FirestorePaths.users)
        .doc(payout.teacherId)
        .get();
    final d           = userSnap.data() ?? {};
    final bankName    = d['bankName']          as String? ?? '';
    final accountNo   = d['bankAccountNumber'] as String? ?? '';
    final accountName = d['bankAccountName']   as String? ?? '';
    final bankCode    = _bankCodes[bankName]   ?? '';

    if (!context.mounted) return;

    final noteCtrl = TextEditingController();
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

    if (confirmed == true && context.mounted) {
      await ref.read(paymentViewModelProvider.notifier).markPayoutPaid(
        payout.payoutId,
        note: noteCtrl.text.trim().isEmpty ? null : noteCtrl.text.trim(),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Đã xác nhận thanh toán'),
          backgroundColor: Color(0xFF16a34a),
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  Widget _empty() => const Center(child: Column(mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.check_circle_outline, color: Colors.white24, size: 48),
        SizedBox(height: 12),
        Text('Không có khoản nào cần chuyển',
            style: TextStyle(color: Colors.white38, fontSize: 14)),
        SizedBox(height: 4),
        Text('Tất cả đã được thanh toán',
            style: TextStyle(color: Colors.white24, fontSize: 11)),
      ]));
}

// ── Dialog: QR + xác nhận ────────────────────────────────────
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
      'LuongGV ${payout.milestone} ${(payout.courseTitle ?? payout.courseId).replaceAll(' ', '')}';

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
    backgroundColor: const Color(0xFF1e293b),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
    title: const Text('Chuyển khoản lương GV',
        style: TextStyle(color: Colors.white, fontSize: 15)),
    content: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min, children: [
      // Thông tin
      _InfoRow('Giáo viên',
          accountName.isNotEmpty ? accountName : payout.teacherName ?? ''),
      _InfoRow('Khóa học', payout.courseTitle ?? payout.courseId, maxLines: 2),
      _InfoRow('Đợt thanh toán', payout.milestoneLabel),
      _InfoRow('Số tiền', payout.formattedAmount, highlight: true),
      if (bankName.isNotEmpty)   _InfoRow('Ngân hàng', bankName),
      if (accountNo.isNotEmpty)  _InfoRow('Số TK', accountNo, copyable: true),
      if (accountName.isNotEmpty) _InfoRow('Chủ TK', accountName),
      _InfoRow('Nội dung CK', _description, copyable: true),

      const SizedBox(height: 16),

      // VietQR
      if (_qrUrl != null) ...[
        const Divider(color: Color(0xFF334155)),
        const SizedBox(height: 8),
        const Text('Quét QR để chuyển khoản nhanh',
            style: TextStyle(color: Colors.white60, fontSize: 11)),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.network(
            _qrUrl!,
            width: 240, height: 240,
            fit: BoxFit.contain,
            loadingBuilder: (_, child, prog) => prog == null
                ? child
                : const SizedBox(width: 240, height: 240,
                    child: Center(child: CircularProgressIndicator(
                        color: Color(0xFF3b82f6), strokeWidth: 2))),
            errorBuilder: (_, __, ___) => Container(
              width: 240, height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFF0f172a),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF334155)),
              ),
              child: const Center(child: Text(
                  'Không tải được QR\nKiểm tra thông tin ngân hàng GV',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white38, fontSize: 11))),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text('Hỗ trợ: ${_bankCodes.keys.take(6).join(' • ')}...',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white24, fontSize: 9)),
      ] else ...[
        Container(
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
        ),
      ],

      const SizedBox(height: 14),
      TextField(
        controller: noteCtrl,
        style: const TextStyle(color: Colors.white, fontSize: 12),
        decoration: const InputDecoration(
          hintText: 'Ghi chú (tuỳ chọn)',
          hintStyle: TextStyle(color: Colors.white38, fontSize: 12),
          contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Color(0xFF334155))),
          focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: Color(0xFF3b82f6))),
        ),
      ),
      const SizedBox(height: 4),
    ])),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Huỷ',
            style: TextStyle(color: Color(0xFF94a3b8))),
      ),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFF16a34a),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8)),
        ),
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Đã chuyển khoản'),
      ),
    ],
  );
}

// ── Payout card trong danh sách ──────────────────────────────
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
        color: const Color(0xFF1e293b),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: const Color(0xFF3b82f6).withValues(alpha: 0.35)),
      ),
      child: Row(children: [
        Container(
          width: 42, height: 42,
          decoration: BoxDecoration(
            color: const Color(0xFF3b82f6).withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.person_outline,
              color: Color(0xFF3b82f6), size: 20),
        ),
        const SizedBox(width: 10),
        Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(payout.teacherName ?? 'GV',
              style: const TextStyle(color: Colors.white,
                  fontSize: 13, fontWeight: FontWeight.w600)),
          Text(payout.courseTitle ?? payout.courseId,
              style: const TextStyle(color: Colors.white54, fontSize: 10),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Row(children: [
            _chip(payout.milestoneLabel, const Color(0xFF7c3aed)),
            const SizedBox(width: 4),
            _chip(payout.formattedAmount, const Color(0xFF16a34a)),
          ]),
        ])),
        const SizedBox(width: 8),
        Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF3b82f6),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.qr_code, color: Colors.white, size: 14),
              SizedBox(width: 4),
              Text('Xem QR', style: TextStyle(
                  color: Colors.white, fontSize: 11,
                  fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
      ]),
    ),
  );

  Widget _chip(String label, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(5),
    ),
    child: Text(label, style: TextStyle(color: color, fontSize: 9,
        fontWeight: FontWeight.w600)),
  );
}

// ── Info row ─────────────────────────────────────────────────
class _InfoRow extends StatelessWidget {
  const _InfoRow(this.label, this.value,
      {this.highlight = false, this.copyable = false, this.maxLines = 1});
  final String label, value;
  final bool highlight, copyable;
  final int maxLines;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(width: 108,
          child: Text(label,
              style: const TextStyle(color: Colors.white38, fontSize: 11))),
      Expanded(child: Text(value,
          maxLines: maxLines, overflow: TextOverflow.ellipsis,
          style: TextStyle(
              color: highlight ? const Color(0xFF16a34a) : Colors.white70,
              fontSize: 11,
              fontWeight: highlight ? FontWeight.w700 : FontWeight.normal))),
      if (copyable) GestureDetector(
        onTap: () {
          Clipboard.setData(ClipboardData(text: value));
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Đã sao chép'),
            duration: Duration(seconds: 1),
            behavior: SnackBarBehavior.floating,
          ));
        },
        child: const Padding(
          padding: EdgeInsets.only(left: 6),
          child: Icon(Icons.copy_outlined, size: 13, color: Colors.white38),
        ),
      ),
    ]),
  );
}
