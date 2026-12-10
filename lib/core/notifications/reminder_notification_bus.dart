import 'package:flutter/foundation.dart';

/// Tipo do payload do aviso de consulta.
const appointmentReminderKind = 'appointment';

/// Tipo do payload do lembrete de check-in.
const checkInReminderKind = 'checkin';

/// Pedidos de UI vindos dos avisos sem botão (consulta e check-in).
///
/// O toque só abre a aba: consulta na Pasta clínica, check-in no Dia. Cada
/// valor é um contador, como em `TaskNotificationBus`.
class ReminderNotificationBus {
  ReminderNotificationBus._();

  static final ValueNotifier<int> openClinicalFolder = ValueNotifier<int>(0);
  static final ValueNotifier<int> openCheckIn = ValueNotifier<int>(0);

  static void requestOpenClinicalFolder() => openClinicalFolder.value++;

  static void requestOpenCheckIn() => openCheckIn.value++;
}
