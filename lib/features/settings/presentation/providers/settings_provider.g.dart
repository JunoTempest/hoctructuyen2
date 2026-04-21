// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'settings_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(NotifPrefs)
const notifPrefsProvider = NotifPrefsProvider._();

final class NotifPrefsProvider
    extends $NotifierProvider<NotifPrefs, Map<String, bool>> {
  const NotifPrefsProvider._()
      : super(
          from: null,
          argument: null,
          retry: null,
          name: r'notifPrefsProvider',
          isAutoDispose: true,
          dependencies: null,
          $allTransitiveDependencies: null,
        );

  @override
  String debugGetCreateSourceHash() => _$notifPrefsHash();

  @$internal
  @override
  NotifPrefs create() => NotifPrefs();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(Map<String, bool> value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<Map<String, bool>>(value),
    );
  }
}

String _$notifPrefsHash() => r'84b709ef3aaa32d126415f03654bb1198227b087';

abstract class _$NotifPrefs extends $Notifier<Map<String, bool>> {
  Map<String, bool> build();
  @$mustCallSuper
  @override
  void runBuild() {
    final created = build();
    final ref = this.ref as $Ref<Map<String, bool>, Map<String, bool>>;
    final element = ref.element as $ClassProviderElement<
        AnyNotifier<Map<String, bool>, Map<String, bool>>,
        Map<String, bool>,
        Object?,
        Object?>;
    element.handleValue(ref, created);
  }
}
