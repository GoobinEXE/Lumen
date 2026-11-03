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
  });

  final String id;
  final CareContactRole role;
  final String? displayName;
  final String phone;
  final DateTime updatedAt;

  /// Data e hora da próxima consulta, se a pessoa marcou.
  final DateTime? nextAppointment;

  bool hasUpcomingAppointment(DateTime now) =>
      nextAppointment != null && nextAppointment!.isAfter(now);

  CareContact copyWith({
    String? id,
    CareContactRole? role,
    String? displayName,
    bool clearDisplayName = false,
    String? phone,
    DateTime? updatedAt,
    DateTime? nextAppointment,
    bool clearNextAppointment = false,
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
  };

  factory CareContact.fromMap(Map<String, dynamic> map) {
    final updatedAtRaw = map['updatedAt'];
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
        contact.nextAppointment!.isBefore(nearest.nextAppointment!)) {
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
  final upcoming = [
    for (final contact in contacts)
      if (contact.hasUpcomingAppointment(now)) contact,
  ]..sort((a, b) => a.nextAppointment!.compareTo(b.nextAppointment!));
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
