import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/persistence/async_mutex.dart';
import '../../../core/providers.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../medications/domain/medication.dart';
import '../../medications/presentation/providers/medication_providers.dart';
import '../../profile/data/user_profile_repository.dart';
import '../domain/bedtime.dart';
import '../service/bedtime_reminder_service.dart';

const bedtimeSettingsKey = 'noa_bedtime_v1';
const windDownKey = 'noa_wind_down_v1';

Map<String, dynamic>? _readMap(SharedPreferences prefs, String key) {
  final raw = prefs.getString(key);
  if (raw == null || raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
  } catch (_) {
    return null;
  }
}

BedtimeSettings readBedtimeSettings(SharedPreferences prefs) {
  final map = _readMap(prefs, bedtimeSettingsKey);
  return map == null ? const BedtimeSettings() : BedtimeSettings.fromMap(map);
}

final bedtimeReminderServiceProvider = Provider<BedtimeReminderService>(
  (ref) => BedtimeReminderService(ref.watch(sharedPreferencesProvider)),
);

final bedtimeSettingsProvider =
    StateNotifierProvider<BedtimeSettingsNotifier, BedtimeSettings>(
      (ref) => BedtimeSettingsNotifier(ref),
    );

class BedtimeSettingsNotifier extends StateNotifier<BedtimeSettings> {
  BedtimeSettingsNotifier(this._ref)
    : super(readBedtimeSettings(_ref.read(sharedPreferencesProvider)));

  final Ref _ref;

  Future<void> update(BedtimeSettings next) async {
    state = next;
    await _ref
        .read(sharedPreferencesProvider)
        .setString(bedtimeSettingsKey, jsonEncode(next.toMap()));
    await sync();
  }

  /// Replaneja o aviso do preparo com a hora de dormir atual do Perfil.
  Future<void> sync() {
    return _ref
        .read(bedtimeReminderServiceProvider)
        .sync(
          state,
          _ref.read(appLocalizationsProvider),
          sleepTime: _ref.read(userProfileProvider).rhythm.sleepTime,
          clock: readLumenDayClock(_ref.read(sharedPreferencesProvider)),
        );
  }
}

/// Lista do preparo da noite. Zera quando o dia do Lumen vira.
class WindDownNotifier extends StateNotifier<WindDownState> {
  WindDownNotifier(this._prefs, this._today) : super(_read(_prefs, _today()));

  final SharedPreferences _prefs;
  final DateTime Function() _today;

  static WindDownState _read(SharedPreferences prefs, DateTime today) {
    final map = _readMap(prefs, windDownKey);
    final state = map == null ? null : WindDownState.fromMap(map);
    return (state ?? WindDownState(day: today)).forDay(today);
  }

  Future<void> toggle(WindDownItem item) async {
    final next = state.forDay(_today()).toggle(item);
    state = next;
    await PersistenceLocks.dayTools.synchronized(
      () => _prefs.setString(windDownKey, jsonEncode(next.toMap())),
    );
  }
}

final windDownProvider = StateNotifierProvider<WindDownNotifier, WindDownState>(
  (ref) => WindDownNotifier(
    ref.watch(sharedPreferencesProvider),
    () => ref.read(lumenTodayProvider),
  ),
);

/// Remédios que seguem a hora de dormir ganham o horário novo e os avisos
/// de dose são replanejados. Roda quando a hora de dormir do Perfil muda e
/// na abertura do app.
Future<void> alignBedtimeMedications(WidgetRef ref) async {
  final sleepTime = ref.read(userProfileProvider).rhythm.sleepTime;
  final meds = await ref.read(medicationRepositoryProvider).getMedications();
  final changed = realignToBedtime(meds, sleepTime);
  final notifier = ref.read(todayMedicationLogsProvider.notifier);
  for (final med in changed) {
    await notifier.saveMedication(med);
  }
}
