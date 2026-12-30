import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/bedtime/data/bedtime_prefs.dart';
import '../features/bedtime/data/sleep_signals_sync.dart';
import '../features/check_in_reminders/data/check_in_reminder_prefs.dart';
import '../features/therapist_export/data/therapist_contact_repository.dart';

/// Replaneja os avisos sem botão (consulta, check-in e preparo para dormir)
/// na abertura e na volta ao app: a consulta fixa ganha a próxima data, o
/// check-in sorteia os horários dos próximos dias e o preparo segue a hora
/// de dormir do Perfil.
void syncPassiveReminders(WidgetRef ref) {
  ref.read(careContactsProvider.notifier).syncReminders();
  ref.read(checkInReminderSettingsProvider.notifier).sync();
  ref.read(bedtimeSettingsProvider.notifier).sync();
}

/// A hora de acordar ou de dormir do Perfil mudou: remédios que seguem a
/// hora de dormir ganham o horário novo e os avisos que dependem do ritmo
/// são replanejados.
void onRhythmChanged(WidgetRef ref) {
  alignBedtimeMedications(ref);
  syncPassiveReminders(ref);
  refreshBedtimeMode(ref);
}
