import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../domain/appointment_schedule.dart';
import '../domain/care_contact.dart';

/// Rótulo humanizado da função de cada profissional da rede de apoio.
String careContactRoleLabel(AppLocalizations l10n, CareContactRole role) {
  switch (role) {
    case CareContactRole.therapist:
      return l10n.careContactRoleTherapist;
    case CareContactRole.psychologist:
      return l10n.careContactRolePsychologist;
    case CareContactRole.psychiatrist:
      return l10n.careContactRolePsychiatrist;
    case CareContactRole.other:
      return l10n.careContactRoleOther;
  }
}

/// Nome para exibir: o apelido salvo ou, se não houver, a função.
String careContactDisplayName(AppLocalizations l10n, CareContact contact) {
  final name = contact.displayName?.trim();
  if (name != null && name.isNotEmpty) return name;
  return careContactRoleLabel(l10n, contact.role);
}

/// Data e hora da consulta no formato do idioma ativo ("qui., 6 de nov. 14:00").
String careContactAppointmentText(AppLocalizations l10n, DateTime when) {
  return DateFormat.MMMEd(l10n.localeName).add_Hm().format(when);
}

/// Só a hora da consulta ("14:00"), no formato do idioma ativo.
String careContactAppointmentTime(AppLocalizations l10n, DateTime when) {
  return DateFormat.Hm(l10n.localeName).format(when);
}

/// Antecedência do aviso: "15 min", "1 h".
String appointmentLeadLabel(AppLocalizations l10n, int minutes) {
  if (minutes >= 60 && minutes % 60 == 0) {
    return l10n.appointmentLeadHours(minutes ~/ 60);
  }
  return l10n.appointmentLeadMinutes(minutes);
}

String appointmentRepeatLabel(AppLocalizations l10n, AppointmentRepeat repeat) {
  switch (repeat) {
    case AppointmentRepeat.none:
      return l10n.appointmentRepeatNone;
    case AppointmentRepeat.daily:
      return l10n.appointmentRepeatDaily;
    case AppointmentRepeat.weekly:
      return l10n.appointmentRepeatWeekly;
    case AppointmentRepeat.biweekly:
      return l10n.appointmentRepeatBiweekly;
    case AppointmentRepeat.monthly:
      return l10n.appointmentRepeatMonthly;
  }
}
