import '../../../core/notifications/reminder_level.dart';
import '../../../core/time/civil_day.dart';

/// Preparo para dormir (docs/DIA_E_SONO.md, etapa 2.6). A hora de dormir é
/// a do Perfil › Seu ritmo (D7); aqui ficam o aviso e quanto tempo antes
/// ele chega.
class BedtimeSettings {
  const BedtimeSettings({
    this.enabled = false,
    this.leadMinutes = defaultLeadMinutes,
    this.level = ReminderLevel.notification,
  });

  static const defaultLeadMinutes = 60;
  static const leadChoices = <int>[30, 45, 60, 90];

  /// Aviso de início do preparo ligado.
  final bool enabled;

  /// Minutos antes da hora de dormir em que o preparo começa.
  final int leadMinutes;
  final ReminderLevel level;

  BedtimeSettings copyWith({
    bool? enabled,
    int? leadMinutes,
    ReminderLevel? level,
  }) {
    return BedtimeSettings(
      enabled: enabled ?? this.enabled,
      leadMinutes: leadMinutes ?? this.leadMinutes,
      level: level ?? this.level,
    );
  }

  Map<String, dynamic> toMap() => {
    'enabled': enabled,
    'leadMinutes': leadMinutes,
    'level': level.storageKey,
  };

  factory BedtimeSettings.fromMap(Map<String, dynamic> map) {
    final lead = map['leadMinutes'];
    return BedtimeSettings(
      enabled: map['enabled'] == true,
      leadMinutes: lead is int && leadChoices.contains(lead)
          ? lead
          : defaultLeadMinutes,
      level: ReminderLevel.fromStorage(map['level'] as String?),
    );
  }
}

/// Minutos do dia de um HH:mm, ou `null`.
int? _minutesOf(String? hhmm) {
  final match = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(hhmm ?? '');
  if (match == null) return null;
  return int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!);
}

/// Hora de dormir planejada para o dia [day] do Lumen. Hora antes do
/// meio-dia (01:00) é da madrugada seguinte, ainda no mesmo dia do Lumen.
DateTime? plannedBedtime(DateTime day, String? sleepTime) {
  final minutes = _minutesOf(sleepTime);
  if (minutes == null) return null;
  final base = civilDay(day);
  final after = minutes < 12 * 60 ? minutes + 24 * 60 : minutes;
  return base.add(Duration(minutes: after));
}

/// Começo do preparo: [leadMinutes] antes da hora de dormir de [day].
DateTime? windDownStart(DateTime day, String? sleepTime, int leadMinutes) =>
    plannedBedtime(day, sleepTime)?.subtract(Duration(minutes: leadMinutes));

/// O bloco "Preparar para dormir" aparece no Dia do começo do preparo até o
/// dia do Lumen virar (no sono). Sem hora de dormir, não aparece.
bool showWindDown({
  required DateTime now,
  required DateTime today,
  required String? sleepTime,
  required int leadMinutes,
}) {
  final start = windDownStart(today, sleepTime, leadMinutes);
  if (start == null) return false;
  return !now.isBefore(start);
}

/// Itens marcados à mão na lista do preparo. Remédio de dormir e fechamento
/// do dia não entram aqui: a lista lê a dose e o check-in de fechamento.
enum WindDownItem { dimLights, screensAway, alarmSet }

/// Marcações da lista do preparo num dia do Lumen. Vira o dia, zera.
class WindDownState {
  const WindDownState({required this.day, this.checked = const {}});

  final DateTime day;
  final Set<WindDownItem> checked;

  WindDownState forDay(DateTime today) {
    final day = civilDay(today);
    if (isSameCivilDay(this.day, day)) return this;
    return WindDownState(day: day);
  }

  WindDownState toggle(WindDownItem item) {
    final next = Set<WindDownItem>.from(checked);
    if (!next.remove(item)) next.add(item);
    return WindDownState(day: day, checked: next);
  }

  Map<String, dynamic> toMap() => {
    'day': civilDayKey(day),
    'checked': [for (final item in checked) item.name],
  };

  static WindDownState? fromMap(Map<String, dynamic> map) {
    final day = DateTime.tryParse('${map['day']}');
    if (day == null) return null;
    final raw = map['checked'];
    return WindDownState(
      day: civilDay(day),
      checked: {
        if (raw is List)
          for (final name in raw)
            for (final item in WindDownItem.values)
              if (item.name == name) item,
      },
    );
  }
}

/// Hora planejada e hora real de dormir de uma noite.
class BedtimeNight {
  const BedtimeNight({required this.planned, required this.actual});

  final DateTime planned;
  final DateTime actual;

  /// Minutos depois do planejado (negativo quando dormiu antes).
  int get minutesLate => actual.difference(planned).inMinutes;

  /// Até 30 min de diferença para um lado ou para o outro.
  bool get onPlan => minutesLate.abs() <= bedtimeOnPlanMinutes;
}

/// Folga, para cada lado, que ainda conta como noite no horário.
const bedtimeOnPlanMinutes = 30;

/// Noite que começou em [onset] com a hora planejada dela. A noite conta no
/// dia em que começou: dormir à 01:00 do dia 11 é a noite do dia 10.
BedtimeNight? bedtimeNightFor(DateTime onset, String? sleepTime) {
  final night = onset.hour < 12
      ? DateTime(onset.year, onset.month, onset.day - 1)
      : civilDay(onset);
  final planned = plannedBedtime(night, sleepTime);
  if (planned == null) return null;
  return BedtimeNight(planned: planned, actual: onset);
}

/// Noites dos últimos [days] dias, contando de [today] para trás, com a hora
/// real de dormir ([onsets], o início do sono de cada noite) comparada à
/// planejada.
List<BedtimeNight> bedtimeNights({
  required List<DateTime> onsets,
  required String? sleepTime,
  required DateTime today,
  int days = 7,
}) {
  final base = civilDay(today);
  final nights = <BedtimeNight>[];
  for (final onset in onsets) {
    final night = bedtimeNightFor(onset, sleepTime);
    if (night == null) continue;
    final back = civilDaysBetween(civilDay(night.planned), base);
    // Hora de dormir depois da meia-noite: o planejado cai no dia seguinte.
    final nightDay = night.planned.hour < 12 ? back + 1 : back;
    if (nightDay < 0 || nightDay >= days) continue;
    nights.add(night);
  }
  nights.sort((a, b) => a.planned.compareTo(b.planned));
  return nights;
}
