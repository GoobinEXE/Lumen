import 'appointment_schedule.dart';

enum CareContactRole { therapist, psychologist, psychiatrist, other }

extension CareContactRoleCodec on CareContactRole {
  String get code {
    switch (this) {
      case CareContactRole.therapist:
        return 'therapist';
      case CareContactRole.psychologist:
        return 'psychologist';
      case CareContactRole.psychiatrist:
        return 'psychiatrist';
      case CareContactRole.other:
        return 'other';
    }
  }

  static CareContactRole fromCode(String? code) {
    switch (code) {
      case 'therapist':
        return CareContactRole.therapist;
      case 'psychologist':
        return CareContactRole.psychologist;
      case 'psychiatrist':
        return CareContactRole.psychiatrist;
      default:
        return CareContactRole.other;
    }
  }
}

class CareContact {
  const CareContact({
    required this.id,
    required this.role,
    required this.phone,
    required this.updatedAt,
    this.displayName,
    this.nextAppointment,
    this.appointmentRepeat = AppointmentRepeat.none,
    this.appointmentReminder,
  });

  final String id;
  final CareContactRole role;
  final String? displayName;
  final String phone;
  final DateTime updatedAt;

  /// Data e hora da consulta marcada. Com [appointmentRepeat], é a primeira
  /// da série e a próxima sai de [upcomingAppointment].
  final DateTime? nextAppointment;

  /// Repetição da consulta; JSON antigo lê avulsa.
  final AppointmentRepeat appointmentRepeat;

  /// Avisos da consulta; `null` segue o padrão da repetição.
  final AppointmentReminder? appointmentReminder;

  AppointmentReminder get reminder =>
      appointmentReminder ?? AppointmentReminder.defaultsFor(appointmentRepeat);

  /// Próxima consulta depois de [now], já seguindo a repetição.
  DateTime? upcomingAppointment(DateTime now) {
    final anchor = nextAppointment;
    if (anchor == null) return null;
    for (final at in appointmentOccurrences(
      anchor: anchor,
      repeat: appointmentRepeat,
      now: now,
      count: 2,
    )) {
      if (at.isAfter(now)) return at;
    }
    return null;
  }

  bool hasUpcomingAppointment(DateTime now) => upcomingAppointment(now) != null;

  CareContact copyWith({
    String? id,
    CareContactRole? role,
    String? displayName,
    bool clearDisplayName = false,
    String? phone,
    DateTime? updatedAt,
    DateTime? nextAppointment,
    bool clearNextAppointment = false,
    AppointmentRepeat? appointmentRepeat,
    AppointmentReminder? appointmentReminder,
  }) {
    return CareContact(
      id: id ?? this.id,
      role: role ?? this.role,
      displayName: clearDisplayName ? null : (displayName ?? this.displayName),
      phone: phone ?? this.phone,
      updatedAt: updatedAt ?? this.updatedAt,
      nextAppointment: clearNextAppointment
          ? null
          : nextAppointment ?? this.nextAppointment,
      appointmentRepeat: appointmentRepeat ?? this.appointmentRepeat,
      appointmentReminder: appointmentReminder ?? this.appointmentReminder,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'role': role.code,
    'displayName': displayName,
    'phone': phone,
    'updatedAt': updatedAt.toIso8601String(),
    if (nextAppointment != null)
      'nextAppointment': nextAppointment!.toIso8601String(),
    if (appointmentRepeat.recurring)
      'appointmentRepeat': appointmentRepeat.code,
    if (appointmentReminder != null)
      'appointmentReminder': appointmentReminder!.toMap(),
  };

  factory CareContact.fromMap(Map<String, dynamic> map) {
    final updatedAtRaw = map['updatedAt'];
    final repeat = AppointmentRepeat.fromCode(
      map['appointmentRepeat'] as String?,
    );
    final reminderRaw = map['appointmentReminder'];
    return CareContact(
      id: map['id'] as String? ?? '',
      role: CareContactRoleCodec.fromCode(map['role'] as String?),
      displayName: map['displayName'] as String?,
      phone: map['phone'] as String? ?? '',
      updatedAt:
          DateTime.tryParse(updatedAtRaw as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      nextAppointment: DateTime.tryParse(
        map['nextAppointment'] as String? ?? '',
      ),
      appointmentRepeat: repeat,
      appointmentReminder: reminderRaw is Map
          ? AppointmentReminder.fromMap(reminderRaw, repeat: repeat)
          : null,
    );
  }
}

/// Contato com a consulta futura mais próxima, ou `null` sem consulta marcada.
CareContact? nearestUpcomingAppointment(
  List<CareContact> contacts,
  DateTime now,
) {
  CareContact? nearest;
  for (final contact in contacts) {
    if (!contact.hasUpcomingAppointment(now)) continue;
    if (nearest == null ||
        contact
            .upcomingAppointment(now)!
            .isBefore(nearest.upcomingAppointment(now)!)) {
      nearest = contact;
    }
  }
  return nearest;
}

/// Ordem da lista de profissionais: consultas marcadas primeiro, da mais
/// próxima para a mais distante; o resto mantém a ordem salva.
List<CareContact> contactsByNextAppointment(
  List<CareContact> contacts,
  DateTime now,
) {
  final upcoming =
      [
        for (final contact in contacts)
          if (contact.hasUpcomingAppointment(now)) contact,
      ]..sort(
        (a, b) =>
            a.upcomingAppointment(now)!.compareTo(b.upcomingAppointment(now)!),
      );
  return [
    ...upcoming,
    for (final contact in contacts)
      if (!contact.hasUpcomingAppointment(now)) contact,
  ];
}

/// Contatos que recebem o pedido de receita: só os que têm telefone, com quem
/// prescreve (psiquiatra) primeiro.
List<CareContact> refillRequestContacts(List<CareContact> contacts) {
  final withPhone = contacts.where((c) => c.phone.trim().isNotEmpty);
  return [
    ...withPhone.where((c) => c.role == CareContactRole.psychiatrist),
    ...withPhone.where((c) => c.role != CareContactRole.psychiatrist),
  ];
}

/// Código de discagem do país do aparelho. País desconhecido cai no idioma
/// (português sem país = Brasil); sem pista, `null`.
String? callingCodeForRegion(String? countryCode, String? languageCode) {
  const byCountry = {
    'BR': '55',
    'PT': '351',
    'US': '1',
    'CA': '1',
    'ES': '34',
    'MX': '52',
    'AR': '54',
    'CL': '56',
    'CO': '57',
    'JP': '81',
    'GB': '44',
  };
  final country = countryCode?.toUpperCase();
  if (country != null && byCountry.containsKey(country)) {
    return byCountry[country];
  }
  if (country == null && languageCode == 'pt') return '55';
  return null;
}

/// Número vindo da agenda do aparelho, no formato que o WhatsApp aceita.
///
/// A agenda guarda "(11) 99999-0000", "0 21 11 99999-0000" ou "+55 11 …".
/// Com código do país ou "00" na frente, fica o número internacional. Sem
/// código, [defaultCallingCode] (ex.: "55") entra na frente; no Brasil, o
/// zero de discagem e o código da operadora saem antes. Sem código padrão,
/// ficam só os dígitos.
String normalizePickedPhone(String raw, {String? defaultCallingCode}) {
  final trimmed = raw.trim();
  final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return '';
  if (trimmed.startsWith('+')) return '+$digits';
  if (digits.startsWith('00') && digits.length > 4) {
    return '+${digits.substring(2)}';
  }
  final code = defaultCallingCode?.replaceAll(RegExp(r'[^0-9]'), '') ?? '';
  if (code.isEmpty) return digits;
  var national = digits;
  if (code == '55') {
    // 0 + operadora (2 dígitos) + DDD + número: "0 21 11 99999-0000".
    // 0 + DDD + número: "0 11 99999-0000".
    if (national.startsWith('0') &&
        (national.length == 13 || national.length == 14)) {
      national = national.substring(3);
    } else if (national.startsWith('0') &&
        (national.length == 11 || national.length == 12)) {
      national = national.substring(1);
    }
    if (national.startsWith('55') &&
        (national.length == 12 || national.length == 13)) {
      return '+$national';
    }
  } else if (national.startsWith('0')) {
    national = national.substring(1);
  }
  return '+$code$national';
}

/// Telefone para leitura. Número brasileiro salvo só em dígitos vira
/// "+55 11 99999-0000"; o que a pessoa digitou com espaço, traço ou
/// parêntese, e número de outro país, ficam como estão.
String formatPhoneForDisplay(String raw) {
  final value = raw.trim();
  if (!RegExp(r'^\+?\d+$').hasMatch(value)) return value;
  final digits = value.startsWith('+') ? value.substring(1) : value;
  if (!digits.startsWith('55')) return value;
  final local = digits.substring(2);
  if (local.length != 10 && local.length != 11) return value;
  final number = local.substring(2);
  final split = number.length - 4;
  return '+55 ${local.substring(0, 2)} '
      '${number.substring(0, split)}-${number.substring(split)}';
}
