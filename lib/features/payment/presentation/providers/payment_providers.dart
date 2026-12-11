// lib/features/payment/presentation/providers/payment_providers.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../../core/di/firebase_providers.dart';
import '../../../../core/di/notification_providers.dart'; // ← thêm
import '../../data/repositories/payment_repository_impl.dart';
import '../../domain/entities/payment_entity.dart';
import '../../domain/entities/teacher_payout_entity.dart';
import '../../domain/repositories/payment_repository.dart';

part 'payment_providers.g.dart';

// ── DI ──────────────────────────────────────────────────────

final paymentRepositoryProvider = Provider<PaymentRepository>((ref) =>
    PaymentRepositoryImpl(
      ref.watch(firebaseFirestoreProvider),
      ref.read(notificationServiceProvider), // ← thêm
    ));

// ── Stream: lịch sử payment của học sinh ────────────────────

@riverpod
Stream<List<PaymentEntity>> studentPayments(Ref ref, String studentId) =>
    ref.watch(paymentRepositoryProvider).watchStudentPayments(studentId);

// ── Stream: payout của giáo viên ────────────────────────────

@riverpod
Stream<List<TeacherPayoutEntity>> teacherPayouts(Ref ref, String teacherId) =>
    ref.watch(paymentRepositoryProvider).watchTeacherPayouts(teacherId);

// ── Stream: payout ready — admin ────────────────────────────

@riverpod
Stream<List<TeacherPayoutEntity>> pendingPayouts(Ref ref) =>
    ref.watch(paymentRepositoryProvider).watchPendingPayouts();

// ── Stream: tất cả payment — admin ──────────────────────────

@riverpod
Stream<List<PaymentEntity>> allPayments(Ref ref) =>
    ref.watch(paymentRepositoryProvider).watchAllPayments();