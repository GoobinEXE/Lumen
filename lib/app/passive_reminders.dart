import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/check_in_reminders/data/check_in_reminder_prefs.dart';
import '../features/therapist_export/data/therapist_contact_repository.dart';

/// Replaneja os avisos sem botão (consulta e check-in) na abertura e na
/// volta ao app: a consulta fixa ganha a próxima data e o check-in sorteia
/// os horários dos próximos dias.
void syncPassiveReminders(WidgetRef ref) {
  ref.read(careContactsProvider.notifier).syncReminders();
  ref.read(checkInReminderSettingsProvider.notifier).sync();
}
