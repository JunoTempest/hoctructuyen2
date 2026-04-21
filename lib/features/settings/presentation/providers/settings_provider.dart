// lib/features/settings/presentation/providers/settings_provider.dart
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'settings_provider.g.dart';

@riverpod
class NotifPrefs extends _$NotifPrefs {
  @override
  Map<String, bool> build() => {
    'accountActivated': true,
    'courseApproved':   true,
    'classReminder':    true,
    'studentAbsent':    true,
    'absenceApproval':  true,
    'newEnrollment':    true,
    'paymentReceived':  true,
  };

  void toggle(String key) =>
      state = {...state, key: !(state[key] ?? true)};

  void setAll(bool value) =>
      state = state.map((k, _) => MapEntry(k, value));
}
