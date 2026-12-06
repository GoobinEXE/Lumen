import 'care_context.dart';
import 'daily_rhythm.dart';
import 'profile_demographics.dart';
import 'voice_tone_profile.dart';

/// Perfil local e opcional da pessoa (GDD §6/§7). Tudo fica no aparelho.
class UserProfile {
  const UserProfile({
    required this.id,
    this.name,
    required this.updatedAt,
    this.birthDate,
    this.weightKg,
    this.heightCm,
    this.biologicalSex,
    this.voiceToneProfile = VoiceToneProfile.casual,
    this.importedFromHealth = false,
    this.careContext = CareContext.empty,
    this.rhythm = DailyRhythm.empty,
    this.photoFileName,
  });

  final String id;
  final String? name;
  final DateTime updatedAt;
  final DateTime? birthDate;
  final double? weightKg;
  final double? heightCm;
  final String? biologicalSex;
  final VoiceToneProfile voiceToneProfile;
  final bool importedFromHealth;

  /// "Seu acompanhamento": o que a pessoa conta do próprio cuidado.
  final CareContext careContext;

  /// "Seu ritmo": horários habituais e dias de trabalho ou estudo.
  final DailyRhythm rhythm;

  /// Nome do arquivo da foto na pasta de documentos do app. Só o nome: o
  /// caminho da pasta muda entre atualizações no iOS.
  final String? photoFileName;

  String? get trimmedName {
    final value = name?.trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  /// Idade em anos cheios a partir de [birthDate], se presente.
  int? get ageYears {
    final birth = birthDate;
    if (birth == null) return null;
    final now = DateTime.now();
    var age = now.year - birth.year;
    final hadBirthday =
        now.month > birth.month ||
        (now.month == birth.month && now.day >= birth.day);
    if (!hadBirthday) age -= 1;
    return age < 0 ? null : age;
  }

  UserProfile copyWith({
    String? id,
    String? name,
    DateTime? updatedAt,
    DateTime? birthDate,
    double? weightKg,
    double? heightCm,
    String? biologicalSex,
    VoiceToneProfile? voiceToneProfile,
    bool? importedFromHealth,
    CareContext? careContext,
    DailyRhythm? rhythm,
    String? photoFileName,
    bool clearPhoto = false,
    bool clearName = false,
    bool clearBirthDate = false,
    bool clearWeightKg = false,
    bool clearHeightCm = false,
    bool clearBiologicalSex = false,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: clearName ? null : (name ?? this.name),
      updatedAt: updatedAt ?? this.updatedAt,
      birthDate: clearBirthDate ? null : (birthDate ?? this.birthDate),
      weightKg: clearWeightKg ? null : (weightKg ?? this.weightKg),
      heightCm: clearHeightCm ? null : (heightCm ?? this.heightCm),
      biologicalSex: clearBiologicalSex
          ? null
          : (biologicalSex ?? this.biologicalSex),
      voiceToneProfile: voiceToneProfile ?? this.voiceToneProfile,
      importedFromHealth: importedFromHealth ?? this.importedFromHealth,
      careContext: careContext ?? this.careContext,
      rhythm: rhythm ?? this.rhythm,
      photoFileName: clearPhoto ? null : (photoFileName ?? this.photoFileName),
    );
  }

  /// Preenche apenas os campos ainda nulos a partir de [demographics].
  /// Marca [importedFromHealth] quando algum dado foi efetivamente aplicado.
  UserProfile applyDemographicsGaps(ProfileDemographics demographics) {
    final nextBirthDate = birthDate ?? demographics.birthDate;
    final nextWeight = weightKg ?? demographics.weightKg;
    final nextHeight = heightCm ?? demographics.heightCm;
    final nextSex = biologicalSex ?? demographics.biologicalSex;

    final changed =
        (birthDate == null && nextBirthDate != null) ||
        (weightKg == null && nextWeight != null) ||
        (heightCm == null && nextHeight != null) ||
        (biologicalSex == null && nextSex != null);

    if (!changed) return this;

    return copyWith(
      birthDate: nextBirthDate,
      weightKg: nextWeight,
      heightCm: nextHeight,
      biologicalSex: nextSex,
      importedFromHealth: true,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'updatedAt': updatedAt.toIso8601String(),
    'birthDate': birthDate?.toIso8601String(),
    'weightKg': weightKg,
    'heightCm': heightCm,
    'biologicalSex': biologicalSex,
    'voiceToneProfile': voiceToneProfile.toMap(),
    'importedFromHealth': importedFromHealth,
    'careContext': careContext.toMap(),
    'rhythm': rhythm.toMap(),
    'photoFileName': photoFileName,
  };

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    return UserProfile(
      id: map['id'] as String? ?? '',
      name: map['name'] as String?,
      updatedAt:
          DateTime.tryParse(map['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      birthDate: DateTime.tryParse(map['birthDate'] as String? ?? ''),
      weightKg: (map['weightKg'] as num?)?.toDouble(),
      heightCm: (map['heightCm'] as num?)?.toDouble(),
      biologicalSex: map['biologicalSex'] as String?,
      voiceToneProfile: VoiceToneProfile.fromMap(map['voiceToneProfile']),
      importedFromHealth: map['importedFromHealth'] as bool? ?? false,
      careContext: CareContext.fromMap(map['careContext']),
      rhythm: DailyRhythm.fromMap(map['rhythm']),
      photoFileName: _safeFileName(map['photoFileName']),
    );
  }

  /// Aceita só um nome de arquivo simples (sem pasta nem "..").
  static String? _safeFileName(Object? value) {
    if (value is! String) return null;
    final name = value.trim();
    if (name.isEmpty ||
        name.contains('/') ||
        name.contains('\\') ||
        name.contains('..')) {
      return null;
    }
    return name;
  }
}
