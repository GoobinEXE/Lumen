import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/providers.dart';
import '../../profile/data/user_profile_repository.dart';
import '../domain/check_in_reminder_settings.dart';
import '../service/check_in_reminder_service.dart';

const checkInRemindersKey = 'noa_checkin_reminders_v1';

CheckInReminderSettings readCheckInReminderSettings(SharedPreferences prefs) {
  final raw = prefs.getString(checkInRemindersKey);
  if (raw == null || raw.isEmpty) return const CheckInReminderSettings();
  try {
    final map = jsonDecode(raw);
    if (map is! Map) return const CheckInReminderSettings();
    return CheckInReminderSettings.fromMap(Map<String, dynamic>.from(map));
  } catch (_) {
    return const CheckInReminderSettings();
  }
}

final checkInReminderServiceProvider = Provider<CheckInReminderService>(
  (ref) => CheckInReminderService(ref.watch(sharedPreferencesProvider)),
);

final checkInReminderSettingsProvider =
    StateNotifierProvider<
      CheckInReminderSettingsNotifier,
      CheckInReminderSettings
    >((ref) => CheckInReminderSettingsNotifier(ref));

class CheckInReminderSettingsNotifier
    extends StateNotifier<CheckInReminderSettings> {
  CheckInReminderSettingsNotifier(this._ref)
    : super(readCheckInReminderSettings(_ref.read(sharedPreferencesProvider)));

  final Ref _ref;

  Future<void> update(CheckInReminderSettings next) async {
    state = next;
    await _ref
        .read(sharedPreferencesProvider)
        .setString(checkInRemindersKey, jsonEncode(next.toMap()));
    await sync();
  }

  /// Replaneja os próximos dias com o ritmo atual do Perfil.
  Future<void> sync() {
    final rhythm = _ref.read(userProfileProvider).rhythm;
    return _ref
        .read(checkInReminderServiceProvider)
        .sync(
          state,
          _ref.read(appLocalizationsProvider),
          wakeTime: rhythm.wakeTime,
          sleepTime: rhythm.sleepTime,
        );
  }
}
