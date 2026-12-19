import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Tipo do payload do aviso de consulta.
const appointmentReminderKind = 'appointment';

/// Tipo do payload do lembrete de check-in.
const checkInReminderKind = 'checkin';

/// Tipo do payload do aviso de início do preparo para dormir.
const bedtimeReminderKind = 'bedtime';

/// Tipo do payload da notificação de versão nova (APK do site).
const appUpdateReminderKind = 'appUpdate';

/// Pedidos de UI vindos dos avisos sem botão (consulta e check-in).
///
/// O toque abre a aba: consulta na Pasta clínica, check-in e preparo para
/// dormir no Dia. Cada
/// valor é um contador, como em `TaskNotificationBus`. O aviso de
/// fechamento também deixa o dia em [dayClosing], e o Dia abre a gaveta do
/// fechamento daquele dia.
class ReminderNotificationBus {
  ReminderNotificationBus._();

  static final ValueNotifier<int> openClinicalFolder = ValueNotifier<int>(0);
  static final ValueNotifier<int> openCheckIn = ValueNotifier<int>(0);

  /// Dia do Lumen a fechar, pedido pelo toque no aviso. O Dia limpa depois
  /// de abrir a gaveta.
  static final ValueNotifier<DateTime?> dayClosing = ValueNotifier<DateTime?>(
    null,
  );

  /// Página de download pedida pelo toque na notificação de versão nova.
  /// O shell abre o navegador e limpa o valor.
  static final ValueNotifier<String?> appUpdatePage = ValueNotifier<String?>(
    null,
  );

  static void requestOpenClinicalFolder() => openClinicalFolder.value++;

  static void requestOpenAppUpdate(String url) {
    // Mesmo endereço de novo também abre: limpa antes de gravar.
    appUpdatePage.value = null;
    appUpdatePage.value = url;
  }

  static void requestOpenCheckIn({DateTime? closingDay}) {
    if (closingDay != null) dayClosing.value = closingDay;
    openCheckIn.value++;
  }
}

/// Dia que o aviso de fechamento fecha, lido do payload; `null` nos outros
/// lembretes de check-in.
DateTime? closingDayFromPayload(String? payload) {
  if (payload == null || payload.isEmpty) return null;
  try {
    final map = jsonDecode(payload);
    if (map is! Map) return null;
    final raw = map['closing'];
    return raw is String ? DateTime.tryParse(raw) : null;
  } catch (_) {
    return null;
  }
}
