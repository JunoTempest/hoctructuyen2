import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/router/app_router.dart';
import '../../../../core/di/firebase_providers.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState
    extends ConsumerState<ForgotPasswordScreen> {

  final _emailCtrl = TextEditingController();

  bool _sent = false;
  bool _loading = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _emailCtrl.text.trim();

    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập email hợp lệ'),
        ),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      await ref
          .read(firebaseAuthProvider)
          .sendPasswordResetEmail(email: email);

      if (!mounted) return;

      setState(() => _sent = true);

    } catch (e) {

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lỗi: $e'),
        ),
      );

    } finally {

      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quên mật khẩu'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _sent
              ? _buildSentView()
              : _buildForm(),
        ),
      ),
    );
  }

  Widget _buildForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [

        const Text(
          'Nhập email của bạn, chúng tôi sẽ gửi link đặt lại mật khẩu.',
          style: TextStyle(
            color: Color(0xFF64748B),
          ),
        ),

        const SizedBox(height: 20),

        TextFormField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Email',
            prefixIcon: Icon(Icons.email_outlined),
          ),
        ),

        const SizedBox(height: 20),

        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: _loading ? null : _send,
            child: _loading
                ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
                : const Text(
              'Gửi link đặt lại mật khẩu',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSentView() {
    return Column(
      children: [

        const Icon(
          Icons.mark_email_read_outlined,
          size: 64,
          color: Color(0xFF16A34A),
        ),

        const SizedBox(height: 16),

        const Text(
          'Đã gửi!',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          'Kiểm tra email ${_emailCtrl.text} để đặt lại mật khẩu.\n'
              'Kiểm tra cả hộp thư spam.',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Color(0xFF64748B),
          ),
        ),

        const SizedBox(height: 24),

        OutlinedButton(
          onPressed: () => context.go(AppRoutes.login),
          child: const Text(
            'Quay lại đăng nhập',
          ),
        ),
      ],
    );
  }
}