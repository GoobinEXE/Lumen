import '../../../core/time/civil_day.dart';
import '../../routine_mood/domain/mood_entry.dart';

/// O que está travando a pessoa agora. Cada situação tem os próprios passos.
enum UnstuckContext {
  starting,
  scattered,
  overload,
  drained;

  /// Nome gravado no JSON; ausente ou desconhecido lê `null`.
  static UnstuckContext? fromName(Object? raw) {
    for (final value in values) {
      if (value.name == raw) return value;
    }
    return null;
  }
}

/// Até quando um check-in ainda descreve o agora.
const unstuckCheckInWindow = Duration(hours: 4);

/// Situação que o check-in [latest] sugere, ou `null` quando ele não diz nada
/// sobre o agora. [today] é o dia do Lumen; sem ele vale o dia do relógio.
UnstuckContext? suggestUnstuckContext(
  MoodEntry? latest,
  DateTime now, {
  DateTime? today,
}) {
  if (latest == null) return null;
  final age = now.difference(latest.timestamp);
  if (age.isNegative || age > unstuckCheckInWindow) return null;
  if (_closesPastDay(latest, today ?? now)) return null;
  if (latest.sensoryOverload) return UnstuckContext.overload;
  if (latest.focus == FocusState.scattered) return UnstuckContext.scattered;
  if (latest.energy == EnergyLevel.drained) return UnstuckContext.drained;
  if (latest.focus == FocusState.paralyzed) return UnstuckContext.starting;
  return null;
}

/// Check-in mais recente que fala do agora. "Fechar ontem", salvo de manhã,
/// resume um dia que passou e não esconde o check-in feito antes dele.
MoodEntry? latestCheckInForUnstuck(
  Iterable<MoodEntry> entries,
  DateTime now, {
  DateTime? today,
}) {
  MoodEntry? latest;
  for (final entry in entries) {
    if (entry.timestamp.isAfter(now)) continue;
    if (_closesPastDay(entry, today ?? now)) continue;
    if (latest == null || entry.timestamp.isAfter(latest.timestamp)) {
      latest = entry;
    }
  }
  return latest;
}

bool _closesPastDay(MoodEntry entry, DateTime today) =>
    entry.isDayClosing && civilDaysBetween(entry.day, today) > 0;
