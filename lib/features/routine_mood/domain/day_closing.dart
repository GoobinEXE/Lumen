import '../../../core/time/civil_day.dart';
import 'mood_entry.dart';

/// O que a linha de fechamento do Dia mostra agora.
enum DayClosingOfferKind {
  /// O dia de hoje já tem o check-in de fechamento.
  closed,

  /// Noite: fechar o dia de hoje.
  closeToday,

  /// Manhã: o dia anterior ficou sem fechamento.
  closeYesterday,
}

class DayClosingOffer {
  const DayClosingOffer({required this.kind, required this.day, this.closedAt});

  final DayClosingOfferKind kind;

  /// Dia do Lumen que o fechamento fecha (ou fechou).
  final DateTime day;

  /// Hora do fechamento, em [DayClosingOfferKind.closed].
  final DateTime? closedAt;
}

/// Hora em que o Dia passa a oferecer "Fechar o dia": 18:00, ou 3 h antes da
/// hora de dormir do Perfil quando ela vem antes das 21:00.
int dayClosingFromMinutes(String? sleepTime) {
  const evening = 18 * 60;
  final match = RegExp(
    r'^([01]\d|2[0-3]):([0-5]\d)$',
  ).firstMatch(sleepTime ?? '');
  if (match == null) return evening;
  final sleep = int.parse(match.group(1)!) * 60 + int.parse(match.group(2)!);
  // Dormir de madrugada não adianta a noite.
  if (sleep < 12 * 60) return evening;
  final threeBefore = sleep - 180;
  return threeBefore < evening ? threeBefore : evening;
}

/// Decide a linha de fechamento do Dia (docs/DIA_E_SONO.md, etapa 2.5).
///
/// Dia já fechado mostra a hora do fechamento. Até o meio-dia, o dia anterior
/// sem fechamento aparece como "Fechar ontem" quando teve check-in ou quando
/// a pessoa escolheu fechar o dia de manhã ([offerYesterdayAlways]). À noite,
/// a partir de [dayClosingFromMinutes], e de madrugada antes de dormir, o Dia
/// oferece "Fechar o dia". No resto do dia, nada.
DayClosingOffer? dayClosingOffer({
  required DateTime now,
  required DateTime today,
  required List<MoodEntry> entries,
  String? sleepTime,
  bool offerYesterdayAlways = false,
}) {
  final day = civilDay(today);
  final yesterday = DateTime(day.year, day.month, day.day - 1);
  DateTime? closedToday;
  var yesterdayClosed = false;
  var yesterdayHasCheckIn = false;
  for (final entry in entries) {
    final entryDay = entry.day;
    if (isSameCivilDay(entryDay, day) && entry.isDayClosing) {
      if (closedToday == null || entry.timestamp.isAfter(closedToday)) {
        closedToday = entry.timestamp;
      }
    } else if (isSameCivilDay(entryDay, yesterday)) {
      if (entry.isDayClosing) {
        yesterdayClosed = true;
      } else {
        yesterdayHasCheckIn = true;
      }
    }
  }
  if (closedToday != null) {
    return DayClosingOffer(
      kind: DayClosingOfferKind.closed,
      day: day,
      closedAt: closedToday,
    );
  }
  final pastMidnight = civilDaysBetween(day, now) > 0;
  final minutes = now.hour * 60 + now.minute;
  if (!pastMidnight &&
      minutes < 12 * 60 &&
      !yesterdayClosed &&
      (yesterdayHasCheckIn || offerYesterdayAlways)) {
    return DayClosingOffer(
      kind: DayClosingOfferKind.closeYesterday,
      day: yesterday,
    );
  }
  if (pastMidnight || minutes >= dayClosingFromMinutes(sleepTime)) {
    return DayClosingOffer(kind: DayClosingOfferKind.closeToday, day: day);
  }
  return null;
}
