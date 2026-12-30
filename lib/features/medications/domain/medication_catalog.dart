/// Grupo do remédio, para organizar o cadastro e a lista. Não é diagnóstico:
/// diz para que o remédio costuma ser usado.
enum MedicationCategory {
  adhdStimulant,
  adhdNonStimulant,

  /// TDAH escolhido para remédio livre, sem dizer o tipo.
  adhd,
  mood,
  sleep,
  other,
}

/// Como o efeito do remédio se comporta no dia.
enum EffectModel {
  /// Age por dose: começa, tem pico e acaba no mesmo dia (estimulantes,
  /// melatonina). O card mostra a janela.
  doseWindow,

  /// Age pelo uso regular, sem janela por dose (atomoxetina, bupropiona). O
  /// card mostra a constância e a fase de início.
  continuous,

  /// Sem perfil no catálogo: remédio livre. O card não mostra efeito.
  none,
}

/// Como tomar, quando a bula diz. O texto mora no ARB.
enum CatalogInstruction {
  /// Depois de comer, 1 a 2 h antes de dormir (Circadin, EMA).
  afterFoodBeforeBed,

  /// Logo antes de deitar, com 7 a 8 h para dormir (zolpidem, FDA).
  rightBeforeBed,
}

/// Trecho de pico contado a partir da tomada. [at] é o horário médio que a
/// fonte dá; a faixa em volta dele é estimativa do app para desenhar a linha.
/// Sem [at], a própria faixa vem da fonte.
class PeakRange {
  const PeakRange(this.start, this.end, {this.at});

  final Duration start;
  final Duration end;
  final Duration? at;
}

/// Perfil de um remédio que age por dose, tirado da bula ou de estudo. Campo
/// que a fonte não informa fica `null`, e a tela diz que não há o dado.
class DoseEffectProfile {
  const DoseEffectProfile({
    required this.peaks,
    this.onset,
    this.duration,
    this.foodDelay,
  });

  /// Quando o efeito costuma começar.
  final Duration? onset;

  /// Um ou dois picos (Ritalina LA tem dois).
  final List<PeakRange> peaks;

  /// Até quando a fonte mediu efeito. `null`: o card não mostra hora de fim.
  final Duration? duration;

  bool get openEnded => duration == null;

  /// Quanto o pico atrasa quando a dose vem com comida, se a fonte informa.
  final Duration? foodDelay;
}

/// O que a fonte diz sobre o tempo de resposta de um remédio de uso contínuo.
enum ContinuousNote {
  /// Resposta máxima em 4 a 6 semanas (ISRS, MHRA).
  maximalResponse4to6Weeks,

  /// Efeito completo pode levar 4 semanas ou mais (bula Prozac, FDA).
  fullEffect4WeeksOrMore,

  /// Começa em 1 a 2 semanas e cresce por 24 ou mais (Clemow e Bushe, 2015).
  startsIn2GrowsTo24Weeks,

  /// Nível no sangue estável em até 8 dias (bula Wellbutrin XL, FDA).
  steadyLevelIn8Days,
}

/// Perfil de um remédio de uso contínuo: o efeito vem com o uso regular, não
/// com a hora da dose.
class ContinuousEffectProfile {
  const ContinuousEffectProfile({required this.note, required this.noteWeeks});

  final ContinuousNote note;

  /// Por quantas semanas de registro o card repete a nota.
  final int noteWeeks;
}

/// Remédio do catálogo do Lumen. Só entra aqui o que tem fonte; o resto a
/// pessoa cadastra como remédio livre.
class CatalogMedication {
  const CatalogMedication({
    required this.id,
    required this.displayName,
    required this.ingredient,
    required this.category,
    required this.shapeIcon,
    required this.aliases,
    required this.source,
    this.doseProfile,
    this.continuousProfile,
    this.instruction,
    this.immediateReleaseOnly = false,
  });

  final String id;

  /// Nome comercial mais usado no Brasil, como aparece no cadastro.
  final String displayName;

  /// Princípio ativo e forma de liberação.
  final String ingredient;
  final MedicationCategory category;
  final String shapeIcon;

  /// Nomes que a pessoa costuma digitar (marca, genérico, apelido), já sem
  /// acento e em minúsculas.
  final List<String> aliases;

  /// De onde saem os números (bula, agência, estudo).
  final String source;

  final DoseEffectProfile? doseProfile;
  final ContinuousEffectProfile? continuousProfile;

  /// Instrução de uso da bula, quando há.
  final CatalogInstruction? instruction;

  /// Os horários valem só para a liberação imediata. Nome com outra liberação
  /// ("Stilnox CR", "metilfenidato LP") não usa este perfil.
  final bool immediateReleaseOnly;

  EffectModel get effectModel {
    if (doseProfile != null) return EffectModel.doseWindow;
    if (continuousProfile != null) return EffectModel.continuous;
    return EffectModel.none;
  }

  /// Duração da bula em horas inteiras, para o ajuste no cadastro.
  int? get defaultDurationHours {
    final duration = doseProfile?.duration;
    if (duration == null) return null;
    return (duration.inMinutes / 60).round();
  }
}

Duration _h(double hours) => Duration(minutes: (hours * 60).round());

/// Catálogo. Cada número foi conferido na fonte citada em
/// [CatalogMedication.source]. O app não sugere dose: ela vem da receita.
final List<CatalogMedication> medicationCatalog = [
  CatalogMedication(
    id: 'lisdexamfetamine',
    displayName: 'Venvanse',
    ingredient: 'lisdexanfetamina',
    category: MedicationCategory.adhdStimulant,
    shapeIcon: 'capsule',
    aliases: const ['venvanse', 'vyvanse', 'lisdexanfetamina', 'juneve'],
    source:
        'Wigal et al., Behav Brain Funct 2010 (adultos); bula Vyvanse, FDA 2026',
    // Wigal: melhora sobre placebo de 2 h a 14 h. Bula: Tmax da
    // dextroanfetamina 3,8 h em jejum e 4,7 h com refeição gordurosa.
    doseProfile: DoseEffectProfile(
      onset: _h(2),
      peaks: [PeakRange(_h(3), _h(5), at: _h(3.8))],
      duration: _h(14),
      foodDelay: _h(1),
    ),
  ),
  CatalogMedication(
    id: 'methylphenidate_ir',
    displayName: 'Ritalina',
    ingredient: 'metilfenidato, liberação imediata',
    category: MedicationCategory.adhdStimulant,
    shapeIcon: 'tablet',
    aliases: const ['ritalina', 'ritalin', 'metilfenidato'],
    immediateReleaseOnly: true,
    source: 'Bula Ritalin, FDA 2025; Cleveland Clinic, 2000 (duração)',
    // Bula: pico médio em 2 h com 10 mg. Cleveland Clinic: 3 a 4 h de ação.
    doseProfile: DoseEffectProfile(
      peaks: [PeakRange(_h(1), _h(3), at: _h(2))],
      duration: _h(4),
    ),
  ),
  CatalogMedication(
    id: 'methylphenidate_la',
    displayName: 'Ritalina LA',
    ingredient: 'metilfenidato, liberação em duas etapas',
    category: MedicationCategory.adhdStimulant,
    shapeIcon: 'capsule',
    aliases: const ['ritalina la', 'ritalin la'],
    source:
        'Markowitz et al., Clin Pharmacokinet 2003; '
        'Lopez et al., Paediatr Drugs 2003 (duração, crianças)',
    // Markowitz: picos médios em 2,1 h e 5,6 h. Lopez: efeito medido até 8 h.
    doseProfile: DoseEffectProfile(
      peaks: [
        PeakRange(_h(1), _h(3), at: _h(2.1)),
        PeakRange(_h(4.6), _h(6.6), at: _h(5.6)),
      ],
      duration: _h(8),
    ),
  ),
  CatalogMedication(
    id: 'methylphenidate_oros',
    displayName: 'Concerta',
    ingredient: 'metilfenidato, liberação prolongada',
    category: MedicationCategory.adhdStimulant,
    shapeIcon: 'tablet',
    aliases: const ['concerta'],
    source:
        'Bula Concerta, FDA 2026; '
        'Armstrong et al., J Atten Disord 2012 (início, crianças)',
    // Bula: pico entre 6 e 10 h, efeito mantido por 12 h. Armstrong: início
    // em 1 h.
    doseProfile: DoseEffectProfile(
      onset: _h(1),
      peaks: [PeakRange(_h(6), _h(10))],
      duration: _h(12),
    ),
  ),
  CatalogMedication(
    id: 'melatonin_ir',
    displayName: 'Melatonina',
    ingredient: 'melatonina, liberação imediata',
    category: MedicationCategory.sleep,
    shapeIcon: 'tablet',
    aliases: const ['melatonina', 'melatonin'],
    immediateReleaseOnly: true,
    source: 'Thanawala et al., Pharmaceutics 2024',
    // Tmax médio de 0,87 h em jejum.
    doseProfile: DoseEffectProfile(
      peaks: [PeakRange(_h(0.5), _h(1.5), at: _h(0.87))],
    ),
  ),
  CatalogMedication(
    id: 'melatonin_pr',
    displayName: 'Circadin',
    ingredient: 'melatonina 2 mg, liberação prolongada',
    category: MedicationCategory.sleep,
    shapeIcon: 'tablet',
    aliases: const ['circadin'],
    source: 'Bula Circadin, EMA',
    instruction: CatalogInstruction.afterFoodBeforeBed,
    // Tmax de 3 h depois de comer, que é como a bula manda tomar.
    doseProfile: DoseEffectProfile(peaks: [PeakRange(_h(2), _h(4), at: _h(3))]),
  ),
  CatalogMedication(
    id: 'zolpidem',
    displayName: 'Zolpidem',
    ingredient: 'zolpidem, liberação imediata',
    category: MedicationCategory.sleep,
    shapeIcon: 'tablet',
    aliases: const ['zolpidem', 'stilnox', 'ambien'],
    immediateReleaseOnly: true,
    source: 'Bula Ambien, FDA 2025',
    instruction: CatalogInstruction.rightBeforeBed,
    // Tmax médio de 1,6 h. A bula não dá hora de fim do efeito.
    doseProfile: DoseEffectProfile(
      peaks: [PeakRange(_h(1), _h(2.2), at: _h(1.6))],
    ),
  ),
  CatalogMedication(
    id: 'clonazepam',
    displayName: 'Clonazepam',
    ingredient: 'clonazepam',
    category: MedicationCategory.mood,
    shapeIcon: 'tablet',
    aliases: const ['clonazepam', 'rivotril', 'klonopin'],
    source: 'Bula Klonopin, FDA 2025',
    // Pico entre 1 e 4 h; meia-vida de 30 a 40 h.
    doseProfile: DoseEffectProfile(peaks: [PeakRange(_h(1), _h(4))]),
  ),
  const CatalogMedication(
    id: 'escitalopram',
    displayName: 'Escitalopram',
    ingredient: 'escitalopram',
    category: MedicationCategory.mood,
    shapeIcon: 'tablet',
    aliases: ['escitalopram', 'lexapro', 'reconter', 'exodus'],
    source: 'MHRA, módulo de ISRS',
    continuousProfile: ContinuousEffectProfile(
      note: ContinuousNote.maximalResponse4to6Weeks,
      noteWeeks: 6,
    ),
  ),
  const CatalogMedication(
    id: 'sertraline',
    displayName: 'Sertralina',
    ingredient: 'sertralina',
    category: MedicationCategory.mood,
    shapeIcon: 'tablet',
    aliases: ['sertralina', 'zoloft', 'assert', 'tolrest'],
    source: 'MHRA, módulo de ISRS',
    continuousProfile: ContinuousEffectProfile(
      note: ContinuousNote.maximalResponse4to6Weeks,
      noteWeeks: 6,
    ),
  ),
  const CatalogMedication(
    id: 'fluoxetine',
    displayName: 'Fluoxetina',
    ingredient: 'fluoxetina',
    category: MedicationCategory.mood,
    shapeIcon: 'capsule',
    aliases: ['fluoxetina', 'prozac', 'daforin', 'verotina'],
    source: 'Bula Prozac, FDA 2026',
    continuousProfile: ContinuousEffectProfile(
      note: ContinuousNote.fullEffect4WeeksOrMore,
      noteWeeks: 6,
    ),
  ),
  const CatalogMedication(
    id: 'atomoxetine',
    displayName: 'Atentah',
    ingredient: 'atomoxetina',
    category: MedicationCategory.adhdNonStimulant,
    shapeIcon: 'capsule',
    aliases: ['atentah', 'strattera', 'atomoxetina'],
    source: 'Clemow e Bushe, J Psychopharmacol 2015',
    continuousProfile: ContinuousEffectProfile(
      note: ContinuousNote.startsIn2GrowsTo24Weeks,
      noteWeeks: 24,
    ),
  ),
  const CatalogMedication(
    id: 'bupropion',
    displayName: 'Bupropiona',
    ingredient: 'bupropiona',
    category: MedicationCategory.mood,
    shapeIcon: 'tablet',
    aliases: ['bupropiona', 'wellbutrin', 'zyban'],
    source: 'Bula Wellbutrin XL, FDA 2026',
    continuousProfile: ContinuousEffectProfile(
      note: ContinuousNote.steadyLevelIn8Days,
      noteWeeks: 2,
    ),
  ),
];

/// Remédio do catálogo pelo id salvo.
CatalogMedication? catalogById(String? id) {
  if (id == null || id.isEmpty) return null;
  for (final entry in medicationCatalog) {
    if (entry.id == id) return entry;
  }
  return null;
}

/// Tira acento e caixa para comparar nomes digitados.
String normalizeMedicationName(String raw) {
  const from = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const to = 'aaaaaeeeeiiiiooooouuuucn';
  final lower = raw.toLowerCase().trim();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final char = String.fromCharCode(rune);
    final index = from.indexOf(char);
    buffer.write(index >= 0 ? to[index] : char);
  }
  return buffer.toString().replaceAll(RegExp(r'\s+'), ' ');
}

/// Siglas e palavras de outra liberação ou via.
const Set<String> _otherReleaseWords = {
  'la', 'lp', 'xr', 'xl', 'er', 'sr', 'cr', 'cd', 'od', 'ap', 'mr', 'sl',
  'oros', 'retard', 'prolongada', 'prolongado', 'estendida', 'modificada',
  'controlada', 'sublingual', 'spray', 'adesivo', //
};

/// Remédio do catálogo que o nome digitado indica, ou `null` (remédio livre).
///
/// Compara palavras inteiras, para "buprenorfina" não virar bupropiona. O nome
/// mais específico vence ("Ritalina LA" antes de "Ritalina"), e outra
/// liberação de um remédio de liberação imediata fica livre: melhor sem
/// horário do que com o horário errado.
CatalogMedication? matchCatalogByName(String name) {
  final words = normalizeMedicationName(
    name,
  ).split(RegExp(r'[^a-z0-9]+')).where((word) => word.isNotEmpty).toList();
  if (words.isEmpty) return null;
  final text = ' ${words.join(' ')} ';
  CatalogMedication? best;
  var bestLength = 0;
  for (final entry in medicationCatalog) {
    for (final alias in entry.aliases) {
      if (alias.length > bestLength && text.contains(' $alias ')) {
        best = entry;
        bestLength = alias.length;
      }
    }
  }
  if (best != null &&
      best.immediateReleaseOnly &&
      words.any(_otherReleaseWords.contains)) {
    return null;
  }
  return best;
}

/// Sugestões do catálogo para o que a pessoa está digitando.
List<CatalogMedication> searchCatalog(String query) {
  final normalized = normalizeMedicationName(query);
  if (normalized.isEmpty) return List.of(medicationCatalog);
  return [
    for (final entry in medicationCatalog)
      if (entry.aliases.any((alias) => alias.contains(normalized)) ||
          normalizeMedicationName(entry.displayName).contains(normalized))
        entry,
  ];
}
