// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'payment_providers.dart';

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

String _$studentPaymentsHash() => r'0127cea44b7516fcccb2cabe7b25e308f62257c3';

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

String _$teacherPayoutsHash() => r'ca03580f34f4274599f6446e1904c84983dbf9f7';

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

String _$pendingPayoutsHash() => r'452e63a185430c5c08aef0636ff1da8c93f970b7';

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

String _$allPaymentsHash() => r'7f5a3429cbbe08ae2453a6b2a52b4fdebd8bcbe2';
