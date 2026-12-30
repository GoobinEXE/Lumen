import '../../../core/time/civil_day.dart';

/// Estado de um gasto de hiperfoco. Nesta fase só existe `purchased` (o
/// registro simples); cooldown e descarte ficam para o FUT-72.
enum ExpenseStatus { cooldown, purchased, dismissedSaved }

/// Gasto impulsivo (DD §7; o nome do código vem de "gasto de hiperfoco").
/// EXP01: o que foi comprado, quanto custou e quando.
class HyperfocusExpense {
  const HyperfocusExpense({
    required this.id,
    required this.createdAt,
    required this.estimatedCost,
    this.title = '',
    this.hyperfocusCategory = '',
    this.status = ExpenseStatus.purchased,
    this.cooldownEndsAt,
    this.savedAmount = 0,
    this.assignedDay,
    this.purchasedAt,
    this.timeUnknown = false,
  });

  final String id;

  /// Hora do registro. A compra pode ter sido antes; ver [occurredAt].
  final DateTime createdAt;

  /// Momento da compra, quando a pessoa informou a hora.
  final DateTime? purchasedAt;

  /// A pessoa escolheu o dia e deixou a compra sem hora.
  final bool timeUnknown;

  /// Dia do Lumen da compra (o dia vira no sono, não à meia-noite). Registro
  /// antigo sem o campo usa o dia civil de [createdAt].
  final DateTime? assignedDay;
  final double estimatedCost;
  final String title;
  final String hyperfocusCategory;
  final ExpenseStatus status;
  final DateTime? cooldownEndsAt;
  final double savedAmount;

  DateTime get day => civilDay(assignedDay ?? createdAt);

  /// Hora da compra para a linha do dia; nula quando não se sabe. Registro
  /// antigo não separava compra e registro, então vale a hora do registro.
  DateTime? get occurredAt => timeUnknown ? null : purchasedAt ?? createdAt;

  bool countsInMonth(DateTime month) =>
      status == ExpenseStatus.purchased &&
      day.year == month.year &&
      day.month == month.month;

  /// O mesmo registro com outro valor ou outra descrição.
  HyperfocusExpense withDetails({
    required double amount,
    required String title,
  }) => _copy(
    amount: amount,
    title: title,
    day: assignedDay,
    purchasedAt: purchasedAt,
    timeUnknown: timeUnknown,
  );

  /// O mesmo registro com outro dia de compra; [at] nulo é compra sem hora.
  HyperfocusExpense withPurchase({required DateTime day, DateTime? at}) =>
      _copy(
        amount: estimatedCost,
        title: title,
        day: day,
        purchasedAt: at,
        timeUnknown: at == null,
      );

  HyperfocusExpense _copy({
    required double amount,
    required String title,
    required DateTime? day,
    required DateTime? purchasedAt,
    required bool timeUnknown,
  }) => HyperfocusExpense(
    id: id,
    createdAt: createdAt,
    estimatedCost: amount,
    title: title,
    hyperfocusCategory: hyperfocusCategory,
    status: status,
    cooldownEndsAt: cooldownEndsAt,
    savedAmount: savedAmount,
    assignedDay: day,
    purchasedAt: purchasedAt,
    timeUnknown: timeUnknown,
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'createdAt': createdAt.toIso8601String(),
    if (assignedDay != null) 'day': civilDayKey(assignedDay!),
    if (purchasedAt != null) 'purchasedAt': purchasedAt!.toIso8601String(),
    if (timeUnknown) 'timeUnknown': true,
    'estimatedCost': estimatedCost,
    'title': title,
    'hyperfocusCategory': hyperfocusCategory,
    'status': status.name,
    if (cooldownEndsAt != null)
      'cooldownEndsAt': cooldownEndsAt!.toIso8601String(),
    'savedAmount': savedAmount,
  };

  static HyperfocusExpense? fromMap(Map<String, dynamic> map) {
    final id = map['id'];
    final at = DateTime.tryParse('${map['createdAt']}');
    final cost = map['estimatedCost'];
    if (id is! String || at == null || cost is! num) return null;
    return HyperfocusExpense(
      id: id,
      createdAt: at,
      estimatedCost: cost.toDouble(),
      title: '${map['title'] ?? ''}',
      hyperfocusCategory: '${map['hyperfocusCategory'] ?? ''}',
      status: ExpenseStatus.values.firstWhere(
        (s) => s.name == map['status'],
        orElse: () => ExpenseStatus.purchased,
      ),
      cooldownEndsAt: DateTime.tryParse('${map['cooldownEndsAt'] ?? ''}'),
      savedAmount: (map['savedAmount'] as num?)?.toDouble() ?? 0,
      assignedDay: DateTime.tryParse('${map['day'] ?? ''}'),
      purchasedAt: DateTime.tryParse('${map['purchasedAt'] ?? ''}'),
      timeUnknown: map['timeUnknown'] == true,
    );
  }
}

/// Soma dos gastos com dia de compra no mês de [month], pelo dia do Lumen.
/// [throughDay] limita a soma aos primeiros dias do mês.
double expensesTotalForMonth(
  List<HyperfocusExpense> all,
  DateTime month, {
  int? throughDay,
}) {
  var total = 0.0;
  for (final e in all) {
    if (!e.countsInMonth(month)) continue;
    if (throughDay != null && e.day.day > throughDay) continue;
    total += e.estimatedCost;
  }
  return total;
}

/// Maior valor aceito num gasto.
const maxExpenseAmount = 999999999.99;

/// Lê o valor digitado com vírgula ou ponto ("49,90", "1.299,00", "1.299").
///
/// Um separador seguido de exatamente três dígitos é milhar: nenhum preço tem
/// três casas decimais, então "1.299" é mil duzentos e noventa e nove nos
/// quatro idiomas. [decimalDigits] é o número de casas da moeda (0 no iene).
/// Volta nulo quando não é um valor positivo.
double? parseExpenseAmount(String raw, {int decimalDigits = 2}) {
  final text = raw.trim().replaceAll(RegExp(r'[^0-9,.]'), '');
  if (text.isEmpty) return null;
  final split = _decimalIndex(text);
  String digits(String part) => part.replaceAll(RegExp(r'[,.]'), '');
  final whole = digits(split < 0 ? text : text.substring(0, split));
  final cents = split < 0 ? '' : digits(text.substring(split));
  final parsed = double.tryParse(
    '${whole.isEmpty ? '0' : whole}.${cents.isEmpty ? '0' : cents}',
  );
  if (parsed == null) return null;
  final value = double.parse(parsed.toStringAsFixed(decimalDigits));
  return value > 0 ? value : null;
}

/// Posição do separador decimal em [text], ou -1 quando todos são de milhar.
int _decimalIndex(String text) {
  final comma = text.lastIndexOf(',');
  final dot = text.lastIndexOf('.');
  final last = comma > dot ? comma : dot;
  if (last < 0) return -1;
  if (comma >= 0 && dot >= 0) return last;
  // Só um tipo de separador. Repetido, separa milhares ("1.299.000").
  if (text.indexOf(text[last]) != last) return -1;
  final before = text.substring(0, last);
  final grouped =
      text.length - last - 1 == 3 &&
      before.isNotEmpty &&
      before.length <= 3 &&
      !before.startsWith('0');
  return grouped ? -1 : last;
}
