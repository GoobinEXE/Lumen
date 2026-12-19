import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/profile/data/user_profile_repository.dart';
import '../../features/profile/domain/daily_rhythm.dart';
import '../../integrations/health/models/sleep_record.dart';
import '../providers.dart';
import 'lumen_day.dart';

/// Último sono principal lido do app de saúde (início e despertar). Guarda
/// só os dois horários, para o dia do Lumen valer também nos avisos com o
/// app fechado.
const lastSleepKey = 'noa_last_sleep_v1';

SleepBoundary? readLastSleep(SharedPreferences prefs) {
  final raw = prefs.getString(lastSleepKey);
  if (raw == null || raw.isEmpty) return null;
  try {
    return SleepBoundary.fromMap(jsonDecode(raw));
  } catch (_) {
    return null;
  }
}

/// Sono principal mais recente de [records], ou `null` sem noite de 3 h ou
/// mais.
SleepBoundary? latestMainSleep(List<SleepRecord> records) {
  SleepBoundary? best;
  for (final record in records) {
    final candidate = SleepBoundary(
      onset: record.bedtime,
      wake: record.wakeTime,
    );
    if (candidate.duration < LumenDayClock.minMainSleep) continue;
    if (best == null || candidate.wake.isAfter(best.wake)) best = candidate;
  }
  return best;
}

/// Guarda o sono mais recente de [records] quando ele é mais novo que o
/// guardado. Devolve `true` quando mudou.
Future<bool> rememberLastSleep(
  SharedPreferences prefs,
  List<SleepRecord> records,
) async {
  final latest = latestMainSleep(records);
  if (latest == null) return false;
  final stored = readLastSleep(prefs);
  if (stored != null) {
    if (latest.wake.isBefore(stored.wake)) return false;
    if (latest.wake == stored.wake && latest.onset == stored.onset) {
      return false;
    }
  }
  await prefs.setString(lastSleepKey, jsonEncode(latest.toMap()));
  return true;
}

/// Relógio do dia do Lumen a partir do que está no aparelho: hora de acordar
/// do Perfil e último sono lido.
LumenDayClock readLumenDayClock(SharedPreferences prefs) {
  String? wakeTime;
  final raw = prefs.getString(UserProfileRepository.prefsKey);
  if (raw != null && raw.isNotEmpty) {
    try {
      final map = jsonDecode(raw);
      if (map is Map) wakeTime = DailyRhythm.fromMap(map['rhythm']).wakeTime;
    } catch (_) {
      wakeTime = null;
    }
  }
  return LumenDayClock.fromWakeTime(wakeTime, lastSleep: readLastSleep(prefs));
}

/// Dia do Lumen de agora (ou de [now]).
DateTime lumenToday(SharedPreferences prefs, {DateTime? now}) =>
    readLumenDayClock(prefs).dayOf(now ?? DateTime.now());

/// Relógio do dia do Lumen. Recalcula quando a hora de acordar muda, quando
/// chega um sono novo do app de saúde e na volta ao app.
final lumenDayClockProvider = Provider<LumenDayClock>((ref) {
  ref.watch(userProfileProvider.select((p) => p.rhythm.wakeTime));
  return readLumenDayClock(ref.watch(sharedPreferencesProvider));
});

/// Dia do Lumen de agora. A volta ao app recalcula.
final lumenTodayProvider = Provider<DateTime>((ref) {
  return ref.watch(lumenDayClockProvider).dayOf(DateTime.now());
});
