// lib/features/settings/presentation/widgets/change_password_sheet.dart
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../app/theme/app_theme.dart';
import '../../../../../core/di/firebase_providers.dart';
import '../../../../../features/auth/domain/entities/user_entity.dart';

class ChangePasswordSheet extends ConsumerStatefulWidget {
  const ChangePasswordSheet({super.key, required this.user});
  final UserEntity user;

  @override
  ConsumerState<ChangePasswordSheet> createState() =>
      _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends ConsumerState<ChangePasswordSheet> {
  int  _step    = 0; // 0=chọn cách, 1=đã gửi email, 2=đổi trực tiếp
  bool _loading = false;
  bool _obs1 = true, _obs2 = true, _obs3 = true;
  int  _countdown = 0;
  Timer? _timer;

  final _oldCtrl  = TextEditingController();
  final _newCtrl  = TextEditingController();
  final _confCtrl = TextEditingController();

  @override
  void dispose() {
    _oldCtrl.dispose();
    _newCtrl.dispose();
    _confCtrl.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    _countdown = 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_countdown <= 0) { t.cancel(); return; }
      setState(() => _countdown--);
    });
  }

  Future<void> _sendResetEmail() async {
    setState(() => _loading = true);
    try {
      await ref.read(firebaseAuthProvider)
          .sendPasswordResetEmail(email: widget.user.email);
      _startCountdown();
      setState(() { _step = 1; _loading = false; });
      if (mounted) _snack('📧 Đã gửi email đến ${widget.user.email}', ok: true);
    } catch (e) {
      setState(() => _loading = false);
      if (mounted) _snack('Lỗi: $e');
    }
  }

  Future<void> _changePassword() async {
    if (_newCtrl.text != _confCtrl.text) { _snack('Mật khẩu mới không khớp'); return; }
    if (_newCtrl.text.length < 6)        { _snack('Tối thiểu 6 ký tự'); return; }
    setState(() => _loading = true);
    try {
      final u    = ref.read(firebaseAuthProvider).currentUser!;
      final cred = EmailAuthProvider.credential(
          email: widget.user.email, password: _oldCtrl.text);
      await u.reauthenticateWithCredential(cred);
      await u.updatePassword(_newCtrl.text);
      if (mounted) {
        Navigator.pop(context);
        _snack('✅ Đổi mật khẩu thành công!', ok: true);
      }
    } on FirebaseAuthException catch (e) {
      _snack(e.code == 'wrong-password' ? 'Mật khẩu cũ không đúng' : 'Lỗi: ${e.message}');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String msg, {bool ok = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: ok ? AppColors.success : AppColors.error,
    ));
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(
      bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      left: 20, right: 20, top: 12,
    ),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      _Handle(),
      const SizedBox(height: 16),
      const Text('Đổi mật khẩu',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
      const SizedBox(height: 20),
      if (_step == 0) _buildStep0(),
      if (_step == 1) _buildStep1(),
      if (_step == 2) _buildStep2(),
    ]),
  );

  Widget _buildStep0() => Column(children: [
    Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: AppColors.info.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        const Icon(Icons.email_outlined, color: AppColors.info, size: 18),
        const SizedBox(width: 8),
        Expanded(child: Text(
          'Gửi link đặt lại mật khẩu đến\n${widget.user.email}',
          style: const TextStyle(fontSize: 12, color: AppColors.info),
        )),
      ]),
    ),
    const SizedBox(height: 20),
    _FullBtn(
      label: 'Gửi email xác nhận',
      loading: _loading,
      onPressed: _sendResetEmail,
    ),
    const SizedBox(height: 10),
    TextButton(
      onPressed: () => setState(() => _step = 2),
      child: const Text('Đổi trực tiếp bằng mật khẩu cũ'),
    ),
  ]);

  Widget _buildStep1() => Column(children: [
    const Text(
      'Kiểm tra email và nhấn link đặt lại mật khẩu.',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 13, color: AppColors.textSub),
    ),
    const SizedBox(height: 16),
    TextButton(
      onPressed: _countdown > 0 ? null : _sendResetEmail,
      child: Text(
          _countdown > 0 ? 'Gửi lại sau ${_countdown}s' : 'Gửi lại'),
    ),
    const SizedBox(height: 8),
    _FullBtn(
      label: 'Tiếp tục đổi mật khẩu →',
      loading: false,
      onPressed: () => setState(() => _step = 2),
    ),
  ]);

  Widget _buildStep2() => Column(children: [
    _PwdField(_oldCtrl,  'Mật khẩu cũ',       _obs1,
        () => setState(() => _obs1 = !_obs1)),
    const SizedBox(height: 12),
    _PwdField(_newCtrl,  'Mật khẩu mới',      _obs2,
        () => setState(() => _obs2 = !_obs2)),
    const SizedBox(height: 12),
    _PwdField(_confCtrl, 'Nhập lại mật khẩu', _obs3,
        () => setState(() => _obs3 = !_obs3)),
    const SizedBox(height: 20),
    _FullBtn(
      label: 'Xác nhận đổi mật khẩu',
      loading: _loading,
      onPressed: _changePassword,
    ),
    const SizedBox(height: 8),
  ]);
}

// ── Local helpers ─────────────────────────────────────────────

class _Handle extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 40, height: 4,
      decoration: BoxDecoration(
          color: AppColors.textSub.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(2)),
    ),
  );
}

class _FullBtn extends StatelessWidget {
  const _FullBtn({
    required this.label,
    required this.loading,
    required this.onPressed,
  });
  final String label;
  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity, height: 48,
    child: ElevatedButton(
      onPressed: loading ? null : onPressed,
      child: loading
          ? const SizedBox(width: 20, height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : Text(label),
    ),
  );
}

Widget _PwdField(
  TextEditingController ctrl,
  String label,
  bool obscure,
  VoidCallback toggle,
) =>
    TextField(
      controller: ctrl,
      obscureText: obscure,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          icon: Icon(obscure
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined),
          onPressed: toggle,
        ),
      ),
    );
