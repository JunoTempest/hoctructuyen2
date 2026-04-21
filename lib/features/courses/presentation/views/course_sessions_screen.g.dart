// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'course_sessions_screen.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(courseSessions)
const courseSessionsProvider = CourseSessionsFamily._();

final class CourseSessionsProvider extends $FunctionalProvider<
        AsyncValue<List<Map<String, dynamic>>>,
        List<Map<String, dynamic>>,
        FutureOr<List<Map<String, dynamic>>>>
    with
        $FutureModifier<List<Map<String, dynamic>>>,
        $FutureProvider<List<Map<String, dynamic>>> {
  const CourseSessionsProvider._(
      {required CourseSessionsFamily super.from,
      required String super.argument})
      : super(
          retry: null,
          name: r'courseSessionsProvider',
          isAutoDispose: true,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$courseSessionsHash();

  @override
  String toString() {
    return r'courseSessionsProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<Map<String, dynamic>>> $createElement(
          $ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<Map<String, dynamic>>> create(Ref ref) {
    final argument = this.argument as String;
    return courseSessions(
      ref,
      argument,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CourseSessionsProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$courseSessionsHash() => r'953567016465c4f5848d17d94ee73582999e30fe';

final class CourseSessionsFamily extends $Family
    with
        $FunctionalFamilyOverride<FutureOr<List<Map<String, dynamic>>>,
            String> {
  const CourseSessionsFamily._()
      : super(
          retry: null,
          name: r'courseSessionsProvider',
          dependencies: null,
          $allTransitiveDependencies: null,
          isAutoDispose: true,
        );

  CourseSessionsProvider call(
    String courseId,
  ) =>
      CourseSessionsProvider._(argument: courseId, from: this);

  @override
  String toString() => r'courseSessionsProvider';
}
