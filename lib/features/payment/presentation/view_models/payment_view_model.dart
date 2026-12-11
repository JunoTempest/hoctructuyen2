import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../domain/entities/enrollment_request.dart';
import '../../domain/repositories/payment_repository.dart';
import '../providers/payment_providers.dart';

part 'payment_view_model.g.dart';

@Riverpod(keepAlive: true)
class PaymentViewModel extends _$PaymentViewModel {
  @override
  AsyncValue<void> build() => const AsyncValue.data(null);

  PaymentRepository get _repo => ref.read(paymentRepositoryProvider);

  // ── Học sinh đăng ký khóa học ────────────────────────────

  Future<({String enrollmentId, String paymentId})?> enroll(
      EnrollmentRequest request) async {
    state = const AsyncValue.loading();
    final result = await AsyncValue.guard(
        () => _repo.createEnrollment(request));
    state = result.hasError
        ? AsyncValue.error(result.error!, result.stackTrace!)
        : const AsyncValue.data(null);
    return result.whenOrNull(data: (data) => data);
  }

  // ── Confirm sau VNPay callback ────────────────────────────

  Future<bool> confirmPayment(ConfirmPaymentRequest request) async {
    state = const AsyncValue.loading();
    final result = await AsyncValue.guard(
        () => _repo.confirmPayment(request));
    state = result.hasError
        ? AsyncValue.error(result.error!, result.stackTrace!)
        : const AsyncValue.data(null);
    return !result.hasError;
  }

  // ── Admin xác nhận đã chuyển khoản ───────────────────────

  Future<bool> markPayoutPaid(String payoutId, {String? note}) async {
    state = const AsyncValue.loading();
    final result = await AsyncValue.guard(
        () => _repo.markPayoutPaid(payoutId, note: note));
    state = result.hasError
        ? AsyncValue.error(result.error!, result.stackTrace!)
        : const AsyncValue.data(null);
    return !result.hasError;
  }

  // ── Trigger milestone ─────────────────────────────────────

  Future<void> onSessionCompleted(SessionCompletedRequest request) async {
    await AsyncValue.guard(() => _repo.onSessionCompleted(request));
  }
}
