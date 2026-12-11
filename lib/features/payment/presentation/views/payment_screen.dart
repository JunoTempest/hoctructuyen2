// lib/features/payment/presentation/views/payment_screen.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router/app_router.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../courses/domain/entities/course_entity.dart';
import '../../data/services/vnpay_service.dart';
import '../../domain/entities/enrollment_request.dart';
import '../providers/payment_providers.dart';
import '../view_models/payment_view_model.dart';
import '../widgets/payment_widgets.dart';

class PaymentScreen extends ConsumerStatefulWidget {
  const PaymentScreen({super.key, required this.course});
  final CourseEntity course;

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  bool _loading = false;

  // FIX: lưu enrollmentId + paymentId để cancel khi đóng trang
  String? _pendingEnrollmentId;
  String? _pendingPaymentId;
  bool _paymentCompleted = false;

  @override
  void dispose() {
    // FIX: khi user rời PaymentScreen mà chưa thanh toán → cancel enrollment
    if (!_paymentCompleted &&
        _pendingEnrollmentId != null &&
        _pendingPaymentId != null) {
      ref.read(paymentRepositoryProvider).cancelPendingEnrollment(
        enrollmentId: _pendingEnrollmentId!,
        paymentId:    _pendingPaymentId!,
        courseId:     widget.course.courseId,
      );
    }
    super.dispose();
  }

  Future<void> _pay() async {
    final user = ref.read(authStateStreamProvider).value;
    if (user == null) return;

    setState(() => _loading = true);
    try {
      final vm     = ref.read(paymentViewModelProvider.notifier);
      final result = await vm.enroll(EnrollmentRequest(
        courseId:       widget.course.courseId,
        studentId:      user.id,
        teacherId:      widget.course.teacherId,
        pricePerCourse: widget.course.pricePerCourse,
        totalSessions:  widget.course.totalSessions,
        courseTitle:    widget.course.title,
        studentName:    user.displayName ?? user.email ?? 'Người dùng',
        teacherName:    widget.course.teacherName ?? 'Giáo viên',
      ));

      if (result == null || !mounted) return;

      // FIX: lưu lại để dùng trong dispose()
      _pendingEnrollmentId = result.enrollmentId;
      _pendingPaymentId    = result.paymentId;

      final payUrl = await VNPayService.createPaymentUrl(result.paymentId);
      if (!mounted) return;

      final uri = Uri.parse(payUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri,
            mode: kIsWeb
                ? LaunchMode.platformDefault
                : LaunchMode.externalApplication);
        if (mounted) _showWaitingDialog(result.paymentId, result.enrollmentId);
      } else {
        throw Exception('Không mở được trang thanh toán');
      }
    } catch (e) {
      if (mounted) _showError('$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(String msg) => ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Lỗi: $msg'),
        backgroundColor: Colors.red, behavior: SnackBarBehavior.floating),
  );

  void _showWaitingDialog(String paymentId, String enrollmentId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _PaymentWaitingDialog(
        paymentId:    paymentId,
        enrollmentId: enrollmentId,
        onSuccess: () {
          // FIX: đánh dấu đã thanh toán → dispose() không cancel
          _paymentCompleted = true;
          if (Navigator.canPop(dialogContext)) Navigator.pop(dialogContext);
          ref.invalidate(paymentRepositoryProvider);
          if (mounted) {
            context.go(AppRoutes.myEnrollments);
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('🎉 Thanh toán thành công! Khóa học đã được kích hoạt.'),
              backgroundColor: kPayGreen,
              behavior: SnackBarBehavior.floating,
            ));
          }
        },
        onCancel: () {
          // FIX: user chủ động đóng dialog sau khi timeout
          // dispose() sẽ tự cancel enrollment
          if (Navigator.canPop(dialogContext)) Navigator.pop(dialogContext);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    // FIX: PopScope để cancel enrollment khi nhấn nút back
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, _) {
        // dispose() sẽ xử lý cancel — không cần làm gì thêm ở đây
      },
      child: Scaffold(
        backgroundColor: kPayBg,
        appBar: paymentAppBar('Xác nhận thanh toán'),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            _CourseInfoCard(course: course),
            const SizedBox(height: 16),
            _PaymentBreakdownCard(course: course),
            const SizedBox(height: 16),
            _VNPayInfoCard(),
            const SizedBox(height: 12),
            const _PaymentNotice(),
            const SizedBox(height: 24),
            _PayButton(
              loading: _loading,
              label: 'Thanh toán ${course.formattedPrice}',
              onPressed: _pay,
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => context.pop(),
              child: const Text('Huỷ', style: TextStyle(color: Colors.white38)),
            ),
          ]),
        ),
      ),
    );
  }
}

// ── Sub-widgets ──────────────────────────────────────────────

class _CourseInfoCard extends StatelessWidget {
  const _CourseInfoCard({required this.course});
  final CourseEntity course;

  @override
  Widget build(BuildContext context) => SurfaceCard(
    child: Column(children: [
      Row(children: [
        Container(
          width: 56, height: 56,
          decoration: BoxDecoration(
            color: kPayBlue.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.school_outlined, color: kPayBlue, size: 28),
        ),
        const SizedBox(width: 12),
        Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(course.title, style: const TextStyle(
              color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
              maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 3),
          Text('GV: ${course.teacherName ?? ""}',
              style: const TextStyle(color: Colors.white54, fontSize: 11)),
        ])),
      ]),
      const SizedBox(height: 14),
      const Divider(color: kPayBorder),
      const SizedBox(height: 10),
      _LabelValue('Số buổi học', '${course.totalSessions} buổi'),
      const SizedBox(height: 6),
      _LabelValue('Giá mỗi buổi', course.formattedPricePerSession),
      const SizedBox(height: 6),
      _LabelValue('Lịch học', course.scheduleLabel),
    ]),
  );
}

class _PaymentBreakdownCard extends StatelessWidget {
  const _PaymentBreakdownCard({required this.course});
  final CourseEntity course;

  @override
  Widget build(BuildContext context) => SurfaceCard(
    child: Column(children: [
      const Row(children: [
        Icon(Icons.receipt_long_outlined, color: kPayBlue, size: 16),
        SizedBox(width: 8),
        Text('Chi tiết thanh toán',
            style: TextStyle(color: Colors.white70, fontSize: 13,
                fontWeight: FontWeight.w600)),
      ]),
      const SizedBox(height: 12),
      _LabelValue('Học phí khóa học', course.formattedPrice),
      const SizedBox(height: 4),
      _LabelValue('Phí nền tảng', '0đ', sub: 'Miễn phí'),
      const Divider(color: kPayBorder, height: 20),
      Row(children: [
        const Text('Tổng thanh toán',
            style: TextStyle(color: Colors.white, fontSize: 15,
                fontWeight: FontWeight.w700)),
        const Spacer(),
        Text(course.formattedPrice,
            style: const TextStyle(color: kPayBlue, fontSize: 18,
                fontWeight: FontWeight.w800)),
      ]),
    ]),
  );
}

class _VNPayInfoCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFF0f172a),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: kPayBlue.withValues(alpha: 0.4)),
    ),
    child: Row(children: [
      Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: kPayBlue.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Icons.payment_outlined, color: kPayBlue, size: 20),
      ),
      const SizedBox(width: 10),
      const Expanded(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Thanh toán qua VNPay', style: TextStyle(
            color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
        Text('Hỗ trợ: ATM, Visa/Master, QR Code, Ví điện tử',
            style: TextStyle(color: Colors.white38, fontSize: 10)),
      ])),
    ]),
  );
}

class _PaymentNotice extends StatelessWidget {
  const _PaymentNotice();
  @override
  Widget build(BuildContext context) => const Text(
    '• Sau khi thanh toán, khóa học sẽ được kích hoạt ngay lập tức\n'
        '• Không hoàn tiền sau khi thanh toán thành công\n'
        '• Liên hệ hỗ trợ nếu gặp vấn đề',
    style: TextStyle(color: Colors.white38, fontSize: 10, height: 1.6),
  );
}

class _PayButton extends StatelessWidget {
  const _PayButton({required this.loading, required this.label, required this.onPressed});
  final bool loading;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity, height: 52,
    child: FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFF1d4ed8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      onPressed: loading ? null : onPressed,
      child: loading
          ? const SizedBox(width: 22, height: 22,
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.payment, size: 18),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(
            fontSize: 15, fontWeight: FontWeight.w700)),
      ]),
    ),
  );
}

class _LabelValue extends StatelessWidget {
  const _LabelValue(this.label, this.value, {this.sub});
  final String label, value;
  final String? sub;

  @override
  Widget build(BuildContext context) => Row(children: [
    Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
    const Spacer(),
    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Text(value, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      if (sub != null)
        Text(sub!, style: const TextStyle(color: Colors.white38, fontSize: 10)),
    ]),
  ]);
}

// ── Waiting dialog ────────────────────────────────────────────

class _PaymentWaitingDialog extends ConsumerStatefulWidget {
  const _PaymentWaitingDialog({
    required this.paymentId,
    required this.enrollmentId,
    required this.onSuccess,
    required this.onCancel,
  });
  final String paymentId, enrollmentId;
  final VoidCallback onSuccess, onCancel;

  @override
  ConsumerState<_PaymentWaitingDialog> createState() =>
      _PaymentWaitingDialogState();
}

class _PaymentWaitingDialogState extends ConsumerState<_PaymentWaitingDialog> {
  StreamSubscription<String>? _sub;
  Timer? _timeoutTimer;
  bool _timedOut = false;
  bool _handled  = false;

  @override
  void initState() {
    super.initState();
    _startListening();
    _timeoutTimer = Timer(const Duration(seconds: 90), () {
      if (!mounted || _handled) return;
      setState(() => _timedOut = true);
    });
  }

  void _startListening() {
    _sub = ref
        .read(paymentRepositoryProvider)
        .watchPaymentStatus(widget.paymentId)
        .listen((status) {
      debugPrint('[WaitingDialog] status received: $status');
      if (!mounted || _handled) return;
      if (status == 'completed') {
        _handled = true;
        _sub?.cancel();
        _timeoutTimer?.cancel();
        widget.onSuccess();
      } else if (status == 'failed' || status == 'cancelled') {
        _handled = true;
        _sub?.cancel();
        _timeoutTimer?.cancel();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('❌ Thanh toán thất bại. Vui lòng thử lại.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ));
          widget.onCancel();
        }
      }
    }, onError: (e) {
      debugPrint('[WaitingDialog] stream error: $e');
    });
  }

  Future<void> _manualCheck() async {
    if (_handled) return;
    final status = await ref
        .read(paymentRepositoryProvider)
        .getPaymentStatus(widget.paymentId);
    debugPrint('[WaitingDialog] manual check: $status');
    if (!mounted || _handled) return;
    if (status == 'completed') {
      _handled = true;
      _sub?.cancel();
      _timeoutTimer?.cancel();
      widget.onSuccess();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('⏳ Chưa nhận được xác nhận. VNPay đang xử lý, vui lòng đợi thêm.'),
        backgroundColor: Colors.orange,
        behavior: SnackBarBehavior.floating,
      ));
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    _timeoutTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: kPaySurface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      const CircularProgressIndicator(color: kPayBlue),
      const SizedBox(height: 16),
      const Text('Đang chờ xác nhận thanh toán',
          style: TextStyle(color: Colors.white, fontSize: 14,
              fontWeight: FontWeight.w600),
          textAlign: TextAlign.center),
      const SizedBox(height: 6),
      const Text('Vui lòng hoàn tất thanh toán trên VNPay\nvà quay lại ứng dụng',
          style: TextStyle(color: Colors.white54, fontSize: 11),
          textAlign: TextAlign.center),
      const SizedBox(height: 16),
      TextButton(
        onPressed: _manualCheck,
        child: const Text('Đã thanh toán rồi, kiểm tra lại',
            style: TextStyle(color: kPayBlue, fontSize: 11)),
      ),
      if (_timedOut) ...[
        const SizedBox(height: 4),
        TextButton(
          onPressed: widget.onCancel,
          child: const Text('Đóng',
              style: TextStyle(color: Colors.white38, fontSize: 11)),
        ),
        const SizedBox(height: 4),
        const Text(
          '⚠️ Nếu đã thanh toán, khóa học sẽ được kích hoạt\nkhi VNPay xác nhận (có thể mất vài phút).',
          style: TextStyle(color: Colors.white38, fontSize: 10),
          textAlign: TextAlign.center,
        ),
      ],
    ]),
  );
}