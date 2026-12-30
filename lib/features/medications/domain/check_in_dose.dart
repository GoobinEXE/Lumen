import 'medication_log.dart';

/// Quanto à frente uma dose ainda conta como "a dose de agora" no Check-in.
const Duration kCheckInDoseLookahead = Duration(hours: 1);

/// O que o Check-in sabe das doses de hoje.
class CheckInDoseStatus {
  const CheckInDoseStatus({required this.anyTaken, this.dueDose});

  /// Alguma dose de hoje já foi tomada (no Lumen ou no app Saúde).
  final bool anyTaken;

  /// Dose que o chip "Tomei medicação" marca ao salvar. Só existe quando
  /// nenhuma dose de hoje foi tomada.
  final MedicationLog? dueDose;

  static const none = CheckInDoseStatus(anyTaken: false);
}

/// Lê as doses de hoje para o Check-in.
///
/// A dose devida é a pendente mais perto de [now] entre as vencidas e as que
/// vencem em até [kCheckInDoseLookahead]. Pulada e adiada ainda ativa ficam de
/// fora.
CheckInDoseStatus checkInDoseStatus(
  List<MedicationLog> todayLogs,
  DateTime now,
) {
  if (todayLogs.any((log) => log.isTaken)) {
    return const CheckInDoseStatus(anyTaken: true);
  }
  final limit = now.add(kCheckInDoseLookahead);
  MedicationLog? due;
  Duration? best;
  for (final log in todayLogs) {
    if (log.skipped) continue;
    final snoozedUntil = log.snoozedUntil;
    if (snoozedUntil != null && snoozedUntil.isAfter(now)) continue;
    if (log.scheduledTime.isAfter(limit)) continue;
    final distance = log.scheduledTime.difference(now).abs();
    if (best == null || distance < best) {
      best = distance;
      due = log;
    }
  }
  return CheckInDoseStatus(anyTaken: false, dueDose: due);
}
