import 'dart:convert';

import '../../../core/time/lumen_day.dart';
import '../domain/medication.dart';
import '../domain/medication_log.dart';

/// Próximo instante local em que um horário de dose deve tocar.
DateTime? nextDoseOccurrence({
  required DateTime now,
  required int weekday,
  required int hour,
  required int minute,
}) {
  if (weekday < DateTime.monday || weekday > DateTime.sunday) return null;
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;

  final start = DateTime(now.year, now.month, now.day);
  for (var offset = 0; offset <= 7; offset++) {
    final day = start.add(Duration(days: offset));
    if (day.weekday != weekday) continue;
    final at = DateTime(day.year, day.month, day.day, hour, minute);
    if (at.isAfter(now)) return at;
  }
  return null;
}

class DoseOccurrence {
  const DoseOccurrence({
    required this.time,
    required this.weekday,
    required this.at,
  });

  final String time;
  final int weekday;
  final DateTime at;
}

/// Um alarme por horário e dia da semana, só em dias futuros em relação a [now].
List<DoseOccurrence> upcomingDoseOccurrences({
  required DateTime now,
  required List<String> scheduledTimes,
  required List<int> daysOfWeek,
}) {
  final results = <DoseOccurrence>[];
  for (final raw in scheduledTimes) {
    final parts = raw.split(':');
    final hour = int.tryParse(parts.isEmpty ? '' : parts[0]);
    final minute = int.tryParse(parts.length > 1 ? parts[1] : '');
    if (hour == null || minute == null) continue;
    final time =
        '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
    for (final weekday in daysOfWeek) {
      final at = nextDoseOccurrence(
        now: now,
        weekday: weekday,
        hour: hour,
        minute: minute,
      );
      if (at == null) continue;
      results.add(DoseOccurrence(time: time, weekday: weekday, at: at));
    }
  }
  return results;
}

int doseNotificationId({
  required String medicationId,
  required String time,
  required int weekday,
}) {
  return _stableId('dose|$medicationId|$time|$weekday');
}

/// Semanas de avisos únicos no lugar do aviso semanal de um horário já
/// resolvido. Se a pessoa não abrir o app, elas seguram os lembretes até lá.
const maxSettledSlotWeeks = 4;

/// Teto de avisos de dose com as semanas extras: o iPhone guarda 64 pendentes
/// por app, somando tarefa, consulta e check-in.
const _doseNotificationBudget = 48;

/// Quantas semanas de avisos únicos cabem para [settled] horários resolvidos
/// entre os [slots] da semana. A semana seguinte sempre entra.
int settledSlotWeeks({required int slots, required int settled}) {
  var weeks = 1;
  while (weeks < maxSettledSlotWeeks &&
      slots + settled * weeks <= _doseNotificationBudget) {
    weeks++;
  }
  return weeks;
}

/// Aviso único do mesmo horário, [week] semanas depois da dose resolvida.
int doseWeekNotificationId({
  required String medicationId,
  required String time,
  required int weekday,
  required int week,
}) => _stableId('dose|$medicationId|$time|$weekday|+$week');

/// A dose de [at] já foi tomada ou pulada, então não há o que lembrar.
///
/// Remédio que segue a hora de dormir tem uma dose por noite e o horário pode
/// mudar depois de tomado: vale a dose resolvida da mesma noite.
bool isDoseSettled({
  required Medication medication,
  required DateTime at,
  required Iterable<MedicationLog> logs,
  LumenDayClock clock = const LumenDayClock(),
}) {
  final oneDosePerNight =
      medication.followsBedtime && medication.scheduledTimes.length == 1;
  for (final log in logs) {
    if (log.medicationId != medication.id || !log.isSettled) continue;
    final slot = log.scheduledTime;
    if (slot.year == at.year &&
        slot.month == at.month &&
        slot.day == at.day &&
        slot.hour == at.hour &&
        slot.minute == at.minute) {
      return true;
    }
    if (oneDosePerNight &&
        clock.scheduleDayOf(slot) == clock.scheduleDayOf(at)) {
      return true;
    }
  }
  return false;
}

int snoozeNotificationId(String logId) => _stableId('snooze|$logId');

/// Uma pergunta "Tomou?" por tentativa da mesma dose.
int doseCheckNotificationId(String logId, int attempt) =>
    _stableId('check|$logId|$attempt');

/// Minutos depois do "Vou tomar" em que a pergunta chega. Sem resposta, ela
/// para depois da última.
const doseCheckDelaysMinutes = [10, 20, 30];

int _stableId(String key) {
  var hash = 0x811c9dc5;
  for (final unit in key.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0x7fffffff;
  }
  if (hash == 0) return 1;
  return hash;
}

const medicationDoseKind = 'dose';
const medicationSnoozeKind = 'snooze';
const medicationCheckKind = 'check';
const medicationActionTaken = 'taken';
const medicationActionSnooze = 'snooze';
const medicationActionAcknowledge = 'acknowledge';
const medicationActionNotYet = 'not_yet';

enum ReminderLaunchIntent {
  ignore,
  openMedications,
  taken,
  snooze,
  acknowledge,
  notYet,
}

/// O que fazer com a notificação que abriu o app ou foi tocada.
ReminderLaunchIntent reminderLaunchIntent({
  required bool dismissed,
  required bool selectedAction,
  String? actionId,
  String? payload,
}) {
  if (dismissed) return ReminderLaunchIntent.ignore;
  final action = actionId;
  final hasAction = action != null && action.isNotEmpty;
  if (selectedAction && !hasAction) return ReminderLaunchIntent.ignore;

  final decoded = ReminderPayload.decode(payload);
  if (!hasAction) {
    return decoded == null
        ? ReminderLaunchIntent.ignore
        : ReminderLaunchIntent.openMedications;
  }
  if (decoded == null) return ReminderLaunchIntent.ignore;
  if (action == medicationActionTaken) return ReminderLaunchIntent.taken;
  if (action == medicationActionSnooze) return ReminderLaunchIntent.snooze;
  if (action == medicationActionAcknowledge) {
    return ReminderLaunchIntent.acknowledge;
  }
  if (action == medicationActionNotYet) return ReminderLaunchIntent.notYet;
  return ReminderLaunchIntent.ignore;
}

String medicationDoseCategoryId(String languageCode) =>
    'medication_dose_$languageCode';

/// Aviso de dose com "Vou tomar" e "Adiar".
String medicationDoseConfirmCategoryId(String languageCode) =>
    'medication_dose_confirm_$languageCode';

/// Pergunta "Tomou?" com "Tomei" e "Ainda não".
String medicationCheckCategoryId(String languageCode) =>
    'medication_check_$languageCode';

class ReminderPayload {
  const ReminderPayload({
    required this.kind,
    required this.medicationId,
    required this.name,
    required this.time,
    this.weekday,
    this.logId,
    this.minutes,
    this.confirm = false,
  });

  final String kind;
  final String medicationId;
  final String name;
  final String time;

  /// Dia da semana (1–7) do aviso. O alarme do iPhone cobre vários dias e o
  /// aviso agendado antes deste campo não traz.
  final int? weekday;
  final String? logId;
  final int? minutes;

  /// Remédio que pede confirmação: o botão principal é "Vou tomar".
  final bool confirm;

  String encode() {
    return jsonEncode({
      'kind': kind,
      'medicationId': medicationId,
      'name': name,
      'time': time,
      if (weekday != null) 'weekday': weekday,
      if (logId != null) 'logId': logId,
      if (minutes != null) 'minutes': minutes,
      if (confirm) 'confirm': true,
    });
  }

  static ReminderPayload? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is! Map) return null;
      final medicationId = map['medicationId'] as String?;
      final name = map['name'] as String?;
      final time = map['time'] as String?;
      final kind = map['kind'] as String?;
      if (medicationId == null ||
          name == null ||
          time == null ||
          kind == null) {
        return null;
      }
      return ReminderPayload(
        kind: kind,
        medicationId: medicationId,
        name: name,
        time: time,
        weekday: map['weekday'] is int ? map['weekday'] as int : null,
        logId: map['logId'] as String?,
        minutes: map['minutes'] is int ? map['minutes'] as int : null,
        confirm: map['confirm'] == true,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Horário da dose que um aviso das [time] pedia, tocado em [at].
///
/// Com [weekday] (aviso semanal), é a última vez que esse dia e horário
/// passaram. Depois de uma viagem o aviso ainda segue o fuso antigo e pode
/// tocar horas antes do horário local, por isso a folga de 14 h. Sem
/// [weekday] (alarme do iPhone, que toca na hora local), a folga é curta e
/// [daysOfWeek] tira os dias em que o remédio não é tomado.
DateTime doseSlotFor({
  required String time,
  required DateTime at,
  int? weekday,
  List<int> daysOfWeek = const [],
}) {
  final parts = time.split(':');
  final hour = int.tryParse(parts.isEmpty ? '' : parts[0]) ?? 8;
  final minute = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
  final wanted = weekday != null ? {weekday} : daysOfWeek.toSet();
  final latest = at.add(Duration(hours: weekday != null ? 14 : 3));
  for (var back = -1; back <= 7; back++) {
    final slot = DateTime(at.year, at.month, at.day - back, hour, minute);
    if (slot.isAfter(latest)) continue;
    if (wanted.isEmpty || wanted.contains(slot.weekday)) return slot;
  }
  return DateTime(at.year, at.month, at.day, hour, minute);
}
