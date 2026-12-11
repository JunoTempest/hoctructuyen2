import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/constants/firestore_paths.dart';
import '../../../../../core/di/firebase_providers.dart';
import '../../../../../features/auth/domain/entities/user_entity.dart';
import '../../../auth/domain/entities/payment_info_entity.dart';


class PaymentInfoSheet extends ConsumerStatefulWidget {
  const PaymentInfoSheet({super.key, required this.user, required this.payment});
  final UserEntity user;
  final PaymentInfoEntity? payment;

  @override
  ConsumerState<PaymentInfoSheet> createState() => _PaymentInfoSheetState();
}

class _PaymentInfoSheetState extends ConsumerState<PaymentInfoSheet> {
  final _bankNameCtrl   = TextEditingController();
  final _bankAccCtrl    = TextEditingController();
  final _bankHolderCtrl = TextEditingController();
  bool _loading = false;

  static const _banks = [
    'Vietcombank', 'Techcombank', 'BIDV', 'Agribank', 'VPBank',
    'TPBank', 'ACB', 'MB Bank', 'SHB', 'HDBank', 'VietinBank', 'Sacombank',
  ];

  @override
  void initState() {
    super.initState();
    _bankNameCtrl.text   = widget.payment?.bankName          ?? '';
    _bankAccCtrl.text    = widget.payment?.bankAccountNumber ?? '';
    _bankHolderCtrl.text = widget.payment?.bankAccountName   ?? '';
  }

  @override
  void dispose() {
    _bankNameCtrl.dispose();
    _bankAccCtrl.dispose();
    _bankHolderCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _loading = true);
    try {
      await ref.read(firebaseFirestoreProvider)
          .collection(FirestorePaths.users)
          .doc(widget.user.id)
          .update({
        'bankName':          _bankNameCtrl.text.trim(),
        'bankAccountNumber': _bankAccCtrl.text.trim(),
        'bankAccountName':   _bankHolderCtrl.text.trim(),
      });
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('✅ Đã lưu thông tin thanh toán'),
          backgroundColor: AppColors.success,
        ));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Lỗi: $e'),
        backgroundColor: AppColors.error,
      ));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      left: 20, right: 20, top: 12,
    ),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      // Handle bar
      Center(child: Container(
        width: 40, height: 4,
        decoration: BoxDecoration(
            color: AppColors.textSub.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(2)),
      )),
      const SizedBox(height: 16),
      const Text('Thông tin thanh toán',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      const Text(
        'Admin sẽ chuyển tiền về tài khoản này hàng tháng',
        style: TextStyle(fontSize: 12, color: AppColors.textSub),
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 20),
      DropdownButtonFormField<String>(
        value: _banks.contains(_bankNameCtrl.text) ? _bankNameCtrl.text : null,
        decoration: const InputDecoration(
            labelText: 'Ngân hàng',
            prefixIcon: Icon(Icons.account_balance_outlined)),
        items: _banks.map((b) =>
            DropdownMenuItem(value: b, child: Text(b))).toList(),
        onChanged: (v) => _bankNameCtrl.text = v ?? '',
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _bankAccCtrl,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(
            labelText: 'Số tài khoản',
            prefixIcon: Icon(Icons.credit_card_outlined)),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _bankHolderCtrl,
        textCapitalization: TextCapitalization.characters,
        decoration: const InputDecoration(
            labelText: 'Tên chủ tài khoản (in hoa)',
            prefixIcon: Icon(Icons.person_outline)),
      ),
      const SizedBox(height: 20),
      SizedBox(
        width: double.infinity, height: 48,
        child: ElevatedButton(
          onPressed: _loading ? null : _save,
          child: _loading
              ? const SizedBox(width: 20, height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Lưu thông tin'),
        ),
      ),
      const SizedBox(height: 8),
    ]),
  );
}
