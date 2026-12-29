/// Comparações que o Lumen faz entre os dias com e sem um fator (docs/FASE_3.md).
/// O texto de cada uma fica em `core/localization/pattern_labels.dart`.
enum PatternRule {
  remHardDay,
  shortSleepHardDay,
  lateBedtimeHardDay,
  hrvHardDay,
  movementHardDay,
  daylightLowMood,
  noiseOverload,
  workdayOverload,
  goodSleepGoodDay,
  exerciseGoodDay,
  alcoholRem,
  caffeineShortNight;

  /// Álcool e cafeína não vão para PDF, WhatsApp nem card: as marcações do
  /// check-in já ficam só no aparelho (docs/FASE_3.md, D5).
  bool get exportable =>
      this != PatternRule.alcoholRem && this != PatternRule.caffeineShortNight;
}

/// O que foi contado em cada dia (ou noite) da comparação.
enum PatternOutcome { hardDay, lowMood, overload, goodDay, lowRem, shortNight }

enum PatternStatus {
  /// Menos de [patternMinDays] dias ou menos de [patternMinGroupDays] de um
  /// dos lados.
  tooFewDays,

  /// Dias suficientes, sem diferença clara na direção da regra.
  noDifference,

  /// Entre os sinais iniciais, até 1 em cada 5 pode ser acaso.
  emerging,

  /// Entre os padrões consistentes, até 1 em cada 20 pode ser acaso.
  consistent,
}

const patternMinDays = 10;
const patternMinGroupDays = 3;

/// Diferença mínima entre os dois lados, em fração (0,20 = 20 pontos).
const patternMinRateGap = 0.20;

/// Limites da taxa de achados falsos (Benjamini-Hochberg) sobre o teste exato
/// de Fisher, unilateral na direção da regra. São até 12 comparações de uma
/// vez: olhar o p de cada uma mostraria padrão em dado sem relação nenhuma.
const patternEmergingMaxQ = 0.20;
const patternConsistentMaxQ = 0.05;

/// Um lado da comparação: em quantos dos [days] dias o resultado aconteceu.
class PatternGroup {
  const PatternGroup({required this.hits, required this.days});

  final int hits;
  final int days;

  double get rate => days == 0 ? 0 : hits / days;
}

/// Uma comparação já calculada.
class PatternFinding {
  const PatternFinding({
    required this.rule,
    required this.outcome,
    required this.withFactor,
    required this.withoutFactor,
    required this.status,
    this.pValue = 1,
  });

  final PatternRule rule;
  final PatternOutcome outcome;
  final PatternGroup withFactor;
  final PatternGroup withoutFactor;
  final PatternStatus status;

  /// p da comparação sozinha; ordena os padrões. O [status] usa o valor já
  /// corrigido pelas outras comparações.
  final double pValue;

  int get basedOnDays => withFactor.days + withoutFactor.days;

  bool get isPattern =>
      status == PatternStatus.emerging || status == PatternStatus.consistent;
}

/// Resultado de um período. Uma entrada por regra que se aplica à pessoa.
class PatternReport {
  const PatternReport({
    required this.periodDays,
    required this.checkInDays,
    this.findings = const [],
  });

  static const empty = PatternReport(periodDays: 30, checkInDays: 0);

  final int periodDays;

  /// Dias do período com pelo menos um check-in.
  final int checkInDays;

  /// Consistentes primeiro, depois iniciais, do menor `pValue` para o maior;
  /// em seguida as comparações sem diferença e as com poucos dias.
  final List<PatternFinding> findings;

  List<PatternFinding> get patterns => [
    for (final f in findings)
      if (f.isPattern) f,
  ];

  /// Comparações que ainda não viraram padrão, com pelo menos um dia lido.
  List<PatternFinding> get watching => [
    for (final f in findings)
      if (!f.isPattern && f.basedOnDays > 0) f,
  ];

  /// O que pode ir para PDF, WhatsApp e card.
  List<PatternFinding> get exportable => [
    for (final f in patterns)
      if (f.rule.exportable) f,
  ];
}
