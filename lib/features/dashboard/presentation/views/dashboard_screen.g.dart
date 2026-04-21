// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'dashboard_screen.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(upcomingSessions)
const upcomingSessionsProvider = UpcomingSessionsProvider._();

final class UpcomingSessionsProvider extends $FunctionalProvider<
        AsyncValue<List<Map<String, dynamic>>>,
        List<Map<String, dynamic>>,
        FutureOr<List<Map<String, dynamic>>>>
    with
        $FutureModifier<List<Map<String, dynamic>>>,
        $FutureProvider<List<Map<String, dynamic>>> {
  const UpcomingSessionsProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'upcomingSessionsProvider',
          isAutoDispose: true,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$upcomingSessionsHash();

  @$internal
  @override
  $FutureProviderElement<List<Map<String, dynamic>>> $createElement(
          $ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<Map<String, dynamic>>> create(Ref ref) {
    return upcomingSessions(ref);
  }
}

String _$upcomingSessionsHash() => r'e9a23d172dcf3dc5af0a51ccbae54d2833a9f630';

@ProviderFor(latestTestSession)
const latestTestSessionProvider = LatestTestSessionProvider._();

final class LatestTestSessionProvider extends $FunctionalProvider<
        AsyncValue<Map<String, dynamic>?>,
        Map<String, dynamic>?,
        FutureOr<Map<String, dynamic>?>>
    with
        $FutureModifier<Map<String, dynamic>?>,
        $FutureProvider<Map<String, dynamic>?> {
  const LatestTestSessionProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'latestTestSessionProvider',
          isAutoDispose: true,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$latestTestSessionHash();

  @$internal
  @override
  $FutureProviderElement<Map<String, dynamic>?> $createElement(
          $ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Map<String, dynamic>?> create(Ref ref) {
    return latestTestSession(ref);
  }
}

String _$latestTestSessionHash() => r'415a18906c3f79b03a1f782f366caf491a2e55c4';

@ProviderFor(dashboardStats)
const dashboardStatsProvider = DashboardStatsProvider._();

final class DashboardStatsProvider extends $FunctionalProvider<
        AsyncValue<Map<String, int>>,
        Map<String, int>,
        FutureOr<Map<String, int>>>
    with $FutureModifier<Map<String, int>>, $FutureProvider<Map<String, int>> {
  const DashboardStatsProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'dashboardStatsProvider',
          isAutoDispose: true,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$dashboardStatsHash();

  @$internal
  @override
  $FutureProviderElement<Map<String, int>> $createElement(
          $ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<Map<String, int>> create(Ref ref) {
    return dashboardStats(ref);
  }
}

String _$dashboardStatsHash() => r'd3a6bdb04956ebc4225022a1ae2c097a51383adf';

@ProviderFor(userNotifications)
const userNotificationsProvider = UserNotificationsProvider._();

final class UserNotificationsProvider extends $FunctionalProvider<
        AsyncValue<List<Map<String, dynamic>>>,
        List<Map<String, dynamic>>,
        Stream<List<Map<String, dynamic>>>>
    with
        $FutureModifier<List<Map<String, dynamic>>>,
        $StreamProvider<List<Map<String, dynamic>>> {
  const UserNotificationsProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'userNotificationsProvider',
          isAutoDispose: true,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$userNotificationsHash();

  @$internal
  @override
  $StreamProviderElement<List<Map<String, dynamic>>> $createElement(
          $ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<List<Map<String, dynamic>>> create(Ref ref) {
    return userNotifications(ref);
  }
}

String _$userNotificationsHash() => r'49adc44a4edc6b8c4178c0f5d82ace71db8ae633';

@ProviderFor(unreadCount)
const unreadCountProvider = UnreadCountProvider._();

final class UnreadCountProvider extends $FunctionalProvider<int, int, int>
    with $Provider<int> {
  const UnreadCountProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'unreadCountProvider',
          isAutoDispose: true,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$unreadCountHash();

  @$internal
  @override
  $ProviderElement<int> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  int create(Ref ref) {
    return unreadCount(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(int value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<int>(value),
    );
  }
}

String _$unreadCountHash() => r'4ae69cee853d60b31ad26dc5b32d732a277f3ebd';
