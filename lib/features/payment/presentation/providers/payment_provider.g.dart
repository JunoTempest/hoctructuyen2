// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'payment_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(studentPayments)
const studentPaymentsProvider = StudentPaymentsFamily._();

final class StudentPaymentsProvider extends $FunctionalProvider<
        AsyncValue<List<PaymentEntity>>,
        List<PaymentEntity>,
        Stream<List<PaymentEntity>>>
    with
        $FutureModifier<List<PaymentEntity>>,
        $StreamProvider<List<PaymentEntity>> {
  const StudentPaymentsProvider._(
      {required StudentPaymentsFamily super.from,
      required String super.argument})
      : super(
          retry: null,
          name: r'studentPaymentsProvider',
          isAutoDispose: true,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$studentPaymentsHash();

  @override
  String toString() {
    return r'studentPaymentsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<PaymentEntity>> $createElement(
          $ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<List<PaymentEntity>> create(Ref ref) {
    final argument = this.argument as String;
    return studentPayments(
      ref,
      argument,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is StudentPaymentsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$studentPaymentsHash() => r'4032f1dbced0655a9b0a64827d5462f93050ea29';

final class StudentPaymentsFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<PaymentEntity>>, String> {
  const StudentPaymentsFamily._()
      : super(
          retry: null,
          name: r'studentPaymentsProvider',
          dependencies: null,
          $allTransitiveDependencies: null,
          isAutoDispose: true,
        );

  StudentPaymentsProvider call(
    String studentId,
  ) =>
      StudentPaymentsProvider._(argument: studentId, from: this);

  @override
  String toString() => r'studentPaymentsProvider';
}

@ProviderFor(teacherPayouts)
const teacherPayoutsProvider = TeacherPayoutsFamily._();

final class TeacherPayoutsProvider extends $FunctionalProvider<
        AsyncValue<List<TeacherPayoutEntity>>,
        List<TeacherPayoutEntity>,
        Stream<List<TeacherPayoutEntity>>>
    with
        $FutureModifier<List<TeacherPayoutEntity>>,
        $StreamProvider<List<TeacherPayoutEntity>> {
  const TeacherPayoutsProvider._(
      {required TeacherPayoutsFamily super.from,
      required String super.argument})
      : super(
          retry: null,
          name: r'teacherPayoutsProvider',
          isAutoDispose: true,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$teacherPayoutsHash();

  @override
  String toString() {
    return r'teacherPayoutsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<List<TeacherPayoutEntity>> $createElement(
          $ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<List<TeacherPayoutEntity>> create(Ref ref) {
    final argument = this.argument as String;
    return teacherPayouts(
      ref,
      argument,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is TeacherPayoutsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$teacherPayoutsHash() => r'0544daeb76eec24bdfa96b65a57a74f1c71d539d';

final class TeacherPayoutsFamily extends $Family
    with $FunctionalFamilyOverride<Stream<List<TeacherPayoutEntity>>, String> {
  const TeacherPayoutsFamily._()
      : super(
          retry: null,
          name: r'teacherPayoutsProvider',
          dependencies: null,
          $allTransitiveDependencies: null,
          isAutoDispose: true,
        );

  TeacherPayoutsProvider call(
    String teacherId,
  ) =>
      TeacherPayoutsProvider._(argument: teacherId, from: this);

  @override
  String toString() => r'teacherPayoutsProvider';
}

@ProviderFor(pendingPayouts)
const pendingPayoutsProvider = PendingPayoutsProvider._();

final class PendingPayoutsProvider extends $FunctionalProvider<
        AsyncValue<List<TeacherPayoutEntity>>,
        List<TeacherPayoutEntity>,
        Stream<List<TeacherPayoutEntity>>>
    with
        $FutureModifier<List<TeacherPayoutEntity>>,
        $StreamProvider<List<TeacherPayoutEntity>> {
  const PendingPayoutsProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'pendingPayoutsProvider',
          isAutoDispose: true,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$pendingPayoutsHash();

  @$internal
  @override
  $StreamProviderElement<List<TeacherPayoutEntity>> $createElement(
          $ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<List<TeacherPayoutEntity>> create(Ref ref) {
    return pendingPayouts(ref);
  }
}

String _$pendingPayoutsHash() => r'1813760b7b546fdf2e4d78a4da14b3fef121162b';

@ProviderFor(allPayments)
const allPaymentsProvider = AllPaymentsProvider._();

final class AllPaymentsProvider extends $FunctionalProvider<
        AsyncValue<List<PaymentEntity>>,
        List<PaymentEntity>,
        Stream<List<PaymentEntity>>>
    with
        $FutureModifier<List<PaymentEntity>>,
        $StreamProvider<List<PaymentEntity>> {
  const AllPaymentsProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'allPaymentsProvider',
          isAutoDispose: true,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$allPaymentsHash();

  @$internal
  @override
  $StreamProviderElement<List<PaymentEntity>> $createElement(
          $ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<List<PaymentEntity>> create(Ref ref) {
    return allPayments(ref);
  }
}

String _$allPaymentsHash() => r'd4a27d3649e16d7a97db7c1b58471e89b601a504';

@ProviderFor(PaymentViewModel)
const paymentViewModelProvider = PaymentViewModelProvider._();

final class PaymentViewModelProvider
    extends $NotifierProvider<PaymentViewModel, AsyncValue<void>> {
  const PaymentViewModelProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'paymentViewModelProvider',
          isAutoDispose: true,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$paymentViewModelHash();

  @$internal
  @override
  PaymentViewModel create() => PaymentViewModel();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(AsyncValue<void> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<AsyncValue<void>>(value),
    );
  }
}

String _$paymentViewModelHash() => r'8e2831195fdcf885422416b071a872f52ca08f5f';

abstract class _$PaymentViewModel extends $Notifier<AsyncValue<void>> {
  AsyncValue<void> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final created = build();
    final ref = this.ref as $Ref<AsyncValue<void>, AsyncValue<void>>;
    final element = ref.element as $ClassProviderElement<
        AnyNotifier<AsyncValue<void>, AsyncValue<void>>,
        AsyncValue<void>,
        Object?,
        Object?>;
    element.handleValue(ref, created);
  }
}
