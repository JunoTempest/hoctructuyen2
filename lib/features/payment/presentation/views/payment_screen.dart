// lib/features/payment/presentation/views/payment_screen.dart
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../app/router/app_router.dart';
import '../../../../core/di/firebase_providers.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../courses/domain/entities/course_entity.dart';
import '../../data/services/vnpay_service.dart';
import '../providers/payment_provider.dart';

class PaymentScreen extends ConsumerStatefulWidget {
  const PaymentScreen({super.key, required this.course});
  final CourseEntity course;
  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  bool _loading = false;

  Future<void> _pay() async {
    final user = ref.read(authStateStreamProvider).value;
    if (user == null) return;
    setState(() => _loading = true);
    try {
      // Check đã enrolled chưa
      final db = ref.read(firebaseFirestoreProvider);
      final existing = await db.collection('enrollments')
          .where('courseId',  isEqualTo: widget.course.courseId)
          .where('studentId', isEqualTo: user.id)
          .where('status',    isEqualTo: 'confirmed')
          .limit(1).get();
      if (existing.docs.isNotEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Bạn đã đăng ký khóa học này rồi!'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ));
        return;
      }

      final svc = ref.read(paymentServiceProvider);
      final result = await svc.createEnrollment(
        courseId:       widget.course.courseId,
        studentId:      user.id,
        teacherId:      widget.course.teacherId,
        pricePerCourse: widget.course.pricePerCourse,
        totalSessions:  widget.course.totalSessions,
        courseTitle:    widget.course.title,
        studentName:    user.displayName ?? user.email,
        teacherName:    widget.course.teacherName ?? 'Giáo viên',
      );
      if (result == null || !mounted) return;

      final payUrl = VNPayService.buildPaymentUrl(
        txnRef:    result.paymentId,
        amount:    widget.course.pricePerCourse,
        orderInfo: 'Thanh toan khoa hoc ${widget.course.title}',
        returnUrl: 'https://us-central1-hoctructuyen-b340a.cloudfunctions.net/vnpayReturn',
      );

      final uri = Uri.parse(payUrl);
      if (await canLaunchUrl(uri)) {
        if (kIsWeb) {
          // Web: mở tab mới
          await launchUrl(uri, mode: LaunchMode.platformDefault);
          if (mounted) _showWaitingDialog(result.paymentId, result.enrollmentId);
        } else {
          // Mobile: mở browser ngoài + dialog polling
          await launchUrl(uri, mode: LaunchMode.externalApplication);
          if (mounted) _showWaitingDialog(result.paymentId, result.enrollmentId);
        }
      } else {
        throw Exception('Không mở được trang thanh toán');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Lỗi: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showWaitingDialog(String paymentId, String enrollmentId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => _PaymentWaitingDialog(
        paymentId:    paymentId,
        enrollmentId: enrollmentId,
        course:       widget.course,
        onSuccess: () {
          Navigator.pop(context);
          context.go(AppRoutes.myEnrollments);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('🎉 Thanh toán thành công!'),
            backgroundColor: Color(0xFF16a34a),
            behavior: SnackBarBehavior.floating,
          ));
        },
        onCancel: () => Navigator.pop(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    return Scaffold(
      backgroundColor: const Color(0xFF0a0f1e),
      appBar: AppBar(
        backgroundColor: const Color(0xFF080e1d),
        title: const Text('Xác nhận thanh toán',
            style: TextStyle(color: Colors.white, fontSize: 16)),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1e293b),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF334155)),
            ),
            child: Column(children: [
              Row(children: [
                Container(
                  width: 56, height: 56,
                  decoration: BoxDecoration(
                    color: const Color(0xFF3b82f6).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.school_outlined, color: Color(0xFF3b82f6), size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(course.title, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 3),
                  Text('GV: ${course.teacherName ?? ""}',
                      style: const TextStyle(color: Colors.white54, fontSize: 11)),
                ])),
              ]),
              const SizedBox(height: 14),
              const Divider(color: Color(0xFF334155)),
              const SizedBox(height: 10),
              _row('Số buổi học', '${course.totalSessions} buổi'),
              const SizedBox(height: 6),
              _row('Giá mỗi buổi', course.formattedPricePerSession),
              const SizedBox(height: 6),
              _row('Lịch học', course.scheduleLabel),
            ]),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1e293b),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF334155)),
            ),
            child: Column(children: [
              const Row(children: [
                Icon(Icons.receipt_long_outlined, color: Color(0xFF3b82f6), size: 16),
                SizedBox(width: 8),
                Text('Chi tiết thanh toán',
                    style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
              ]),
              const SizedBox(height: 12),
              _row('Học phí khóa học', course.formattedPrice),
              const SizedBox(height: 4),
              _row('Phí nền tảng', '0đ', sub: 'Miễn phí'),
              const Divider(color: Color(0xFF334155), height: 20),
              Row(children: [
                const Text('Tổng thanh toán',
                    style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                const Spacer(),
                Text(course.formattedPrice,
                    style: const TextStyle(color: Color(0xFF3b82f6), fontSize: 18, fontWeight: FontWeight.w800)),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF0f172a),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF1d4ed8).withValues(alpha: 0.4)),
            ),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF1d4ed8).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.payment_outlined, color: Color(0xFF3b82f6), size: 20),
              ),
              const SizedBox(width: 10),
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Thanh toán qua VNPay',
                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                Text('Hỗ trợ: ATM, Visa/Master, QR Code, Ví điện tử',
                    style: TextStyle(color: Colors.white38, fontSize: 10)),
              ])),
            ]),
          ),
          const SizedBox(height: 12),
          const Text(
            '• Sau khi thanh toán, khóa học sẽ được kích hoạt ngay lập tức\n'
                '• Không hoàn tiền sau khi thanh toán thành công\n'
                '• Liên hệ hỗ trợ nếu gặp vấn đề',
            style: TextStyle(color: Colors.white38, fontSize: 10, height: 1.6),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity, height: 52,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1d4ed8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _loading ? null : _pay,
              child: _loading
                  ? const SizedBox(width: 22, height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.payment, size: 18),
                const SizedBox(width: 8),
                Text('Thanh toán ${course.formattedPrice}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => context.pop(),
            child: const Text('Huỷ', style: TextStyle(color: Colors.white38)),
          ),
        ]),
      ),
    );
  }

  Widget _row(String label, String value, {String? sub}) => Row(children: [
    Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
    const Spacer(),
    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Text(value, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      if (sub != null) Text(sub, style: const TextStyle(color: Colors.white38, fontSize: 10)),
    ]),
  ]);
}

// ── Dialog chờ (chỉ dùng cho Mobile) ─────────────────────────
class _PaymentWaitingDialog extends ConsumerStatefulWidget {
  const _PaymentWaitingDialog({
    required this.paymentId, required this.enrollmentId,
    required this.course, required this.onSuccess, required this.onCancel,
  });
  final String paymentId, enrollmentId;
  final CourseEntity course;
  final VoidCallback onSuccess, onCancel;
  @override
  ConsumerState<_PaymentWaitingDialog> createState() => _PaymentWaitingDialogState();
}

class _PaymentWaitingDialogState extends ConsumerState<_PaymentWaitingDialog> {
  StreamSubscription<DocumentSnapshot>? _sub;
  Timer? _pollTimer;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _listenPaymentStatus();
    _startPolling();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _pollTimer?.cancel();
    super.dispose();
  }

  void _listenPaymentStatus() {
    final db = ref.read(firebaseFirestoreProvider);
    _sub = db.collection('payments').doc(widget.paymentId)
        .snapshots().listen((snap) {
      if (!mounted) return;
      if (snap.data()?['status'] == 'completed') {
        _cleanup(); widget.onSuccess();
      }
    });
  }

  void _startPolling() {
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (!mounted) return;
      await _checkStatus();
    });
  }

  Future<void> _checkStatus() async {
    try {
      final db = ref.read(firebaseFirestoreProvider);
      final snap = await db.collection('payments').doc(widget.paymentId).get();
      if (!mounted) return;
      if (snap.data()?['status'] == 'completed') {
        _cleanup(); widget.onSuccess();
      }
    } catch (_) {}
  }

  void _cleanup() { _sub?.cancel(); _pollTimer?.cancel(); }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: const Color(0xFF1e293b),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    content: Column(mainAxisSize: MainAxisSize.min, children: [
      const CircularProgressIndicator(color: Color(0xFF3b82f6)),
      const SizedBox(height: 16),
      const Text('Đang chờ xác nhận thanh toán',
          style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
          textAlign: TextAlign.center),
      const SizedBox(height: 6),
      const Text('Vui lòng hoàn tất thanh toán trên VNPay\nvà quay lại ứng dụng',
          style: TextStyle(color: Colors.white54, fontSize: 11), textAlign: TextAlign.center),
      const SizedBox(height: 16),
      TextButton(
        onPressed: _checking ? null : () async {
          setState(() => _checking = true);
          await _checkStatus();
          if (mounted) setState(() => _checking = false);
        },
        child: _checking
            ? const SizedBox(width: 14, height: 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF3b82f6)))
            : const Text('Đã thanh toán rồi, kiểm tra lại',
            style: TextStyle(color: Color(0xFF3b82f6), fontSize: 11)),
      ),
      TextButton(
        onPressed: widget.onCancel,
        child: const Text('Huỷ giao dịch',
            style: TextStyle(color: Colors.white38, fontSize: 11)),
      ),
    ]),
  );
}