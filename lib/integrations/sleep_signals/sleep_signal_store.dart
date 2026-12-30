import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../core/persistence/async_mutex.dart';
import '../../core/time/lumen_day_store.dart';
import 'sleep_signal.dart';

/// Registro dos sinais de sono do sistema, só no aparelho.
const sleepSignalsKey = 'noa_sleep_signals_v1';

/// Sinais guardados por até 14 dias.
const sleepSignalsRetention = Duration(days: 14);
const _maxSignals = 300;

List<SleepSignal> _decodeList(String? raw) {
  if (raw == null || raw.isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return const [];
    return [for (final item in decoded) ?SleepSignal.fromMap(item)];
  } catch (_) {
    return const [];
  }
}

List<SleepSignal> readSleepSignals(SharedPreferences prefs) =>
    _decodeList(prefs.getString(sleepSignalsKey));

/// Junta [incoming] ao registro, sem repetir e sem o que passou de 14 dias.
/// Devolve `true` quando algo novo entrou.
Future<bool> recordSleepSignals(
  SharedPreferences prefs,
  List<SleepSignal> incoming, {
  DateTime? now,
}) {
  return PersistenceLocks.dayTools.synchronized(() async {
    if (incoming.isEmpty) return false;
    final cutoff = (now ?? DateTime.now()).subtract(sleepSignalsRetention);
    final current = readSleepSignals(prefs);
    final keys = {for (final s in current) s.dedupeKey};
    final added = [
      for (final s in incoming)
        if (keys.add(s.dedupeKey) && s.start.isAfter(cutoff)) s,
    ];
    if (added.isEmpty) return false;
    final next = [
      for (final s in [...current, ...added])
        if (s.start.isAfter(cutoff)) s,
    ]..sort((a, b) => a.start.compareTo(b.start));
    final kept = next.length > _maxSignals
        ? next.sublist(next.length - _maxSignals)
        : next;
    await prefs.setString(
      sleepSignalsKey,
      jsonEncode([for (final s in kept) s.toMap()]),
    );
    return true;
  });
}

/// Guarda como último sono a noite mais recente dos sinais quando ela é mais
/// nova que a guardada (a do app de saúde ou a de outro sinal). Devolve
/// `true` quando mudou e o dia do Lumen precisa ser recalculado.
Future<bool> rememberSleepFromSignals(SharedPreferences prefs) async {
  final latest = latestSignalSleep(readSleepSignals(prefs));
  if (latest == null) return false;
  final stored = readLastSleep(prefs);
  if (stored != null && !latest.wake.isAfter(stored.wake)) return false;
  await prefs.setString(lastSleepKey, jsonEncode(latest.toMap()));
  return true;
}
