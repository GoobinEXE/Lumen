/// Versão nova já avisada por notificação e quando o aviso saiu.
class AppUpdateNotified {
  const AppUpdateNotified({required this.build, required this.at});

  final int build;
  final DateTime at;

  Map<String, dynamic> toMap() => {'build': build, 'at': at.toIso8601String()};

  static AppUpdateNotified? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final build = raw['build'];
    final at = DateTime.tryParse(raw['at'] as String? ?? '');
    if (build is! int || at == null) return null;
    return AppUpdateNotified(build: build, at: at);
  }
}

/// O que fazer com as notificações de versão nova agora.
class AppUpdateNotificationPlan {
  const AppUpdateNotificationPlan({
    required this.notifyNow,
    required this.reminders,
    this.notified,
  });

  /// Nada a avisar: cancela os lembretes que sobraram.
  static const none = AppUpdateNotificationPlan(
    notifyNow: false,
    reminders: [],
  );

  /// Mostrar a notificação agora (primeira vez desta versão).
  final bool notifyNow;

  /// Lembretes que ainda vão tocar, contados a partir do primeiro aviso.
  final List<DateTime> reminders;

  /// Registro a gravar quando [notifyNow] é verdadeiro.
  final AppUpdateNotified? notified;
}

/// Dias depois do primeiro aviso em que o lembrete volta.
const appUpdateReminderDays = [3, 7];

/// Versão abaixo do mínimo suportado: lembrete nos três dias seguintes.
const appUpdateRequiredReminderDays = [1, 2, 3];

/// Hora local dos lembretes, para não tocar de madrugada.
const appUpdateReminderHour = 10;

/// Planeja as notificações de versão nova.
///
/// [offerBuild] nulo quer dizer que não há o que avisar (app atualizado,
/// aviso desligado ou "Agora não"): os lembretes são cancelados. A primeira
/// vez que um build aparece gera a notificação imediata; os lembretes
/// contam a partir desse dia, para não escorregarem a cada abertura.
AppUpdateNotificationPlan planAppUpdateNotifications({
  required int? offerBuild,
  required bool required,
  required AppUpdateNotified? notified,
  required DateTime now,
}) {
  if (offerBuild == null) return AppUpdateNotificationPlan.none;
  final isNew = notified == null || notified.build != offerBuild;
  final anchor = isNew ? now : notified.at;
  final days = required ? appUpdateRequiredReminderDays : appUpdateReminderDays;
  final reminders = [
    for (final day in days)
      DateTime(
        anchor.year,
        anchor.month,
        anchor.day + day,
        appUpdateReminderHour,
      ),
  ].where((when) => when.isAfter(now)).toList();
  return AppUpdateNotificationPlan(
    notifyNow: isNew,
    reminders: reminders,
    notified: isNew ? AppUpdateNotified(build: offerBuild, at: now) : null,
  );
}
