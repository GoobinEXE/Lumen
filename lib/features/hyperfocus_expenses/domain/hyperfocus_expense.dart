/// Estado de um gasto de hiperfoco. Nesta fase só existe `purchased` (o
/// registro simples); cooldown e descarte ficam para o FUT-72.
enum ExpenseStatus { cooldown, purchased, dismissedSaved }

/// Gasto de hiperfoco (GDD §7). EXP01: o que foi comprado e quanto custou.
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
  });

  final String id;
  final DateTime createdAt;
  final double estimatedCost;
  final String title;
  final String hyperfocusCategory;
  final ExpenseStatus status;
  final DateTime? cooldownEndsAt;
  final double savedAmount;

  Map<String, dynamic> toMap() => {
    'id': id,
    'createdAt': createdAt.toIso8601String(),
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
    );
  }
}

/// Soma dos gastos registrados no mês civil de [month].
double expensesTotalForMonth(List<HyperfocusExpense> all, DateTime month) {
  var total = 0.0;
  for (final e in all) {
    if (e.status != ExpenseStatus.purchased) continue;
    if (e.createdAt.year == month.year && e.createdAt.month == month.month) {
      total += e.estimatedCost;
    }
  }
  return total;
}

/// Lê o valor digitado com vírgula ou ponto decimal ("49,90", "1.299,00").
/// Volta nulo quando não é um valor positivo.
double? parseExpenseAmount(String raw) {
  var text = raw.trim().replaceAll(RegExp(r'[^0-9,.]'), '');
  if (text.isEmpty) return null;
  final lastComma = text.lastIndexOf(',');
  final lastDot = text.lastIndexOf('.');
  if (lastComma >= 0 && lastDot >= 0) {
    final decimal = lastComma > lastDot ? ',' : '.';
    final thousands = decimal == ',' ? '.' : ',';
    text = text.replaceAll(thousands, '').replaceAll(decimal, '.');
  } else if (lastComma >= 0) {
    text = text.replaceAll(',', '.');
  }
  if ('.'.allMatches(text).length > 1) {
    final last = text.lastIndexOf('.');
    text = text.substring(0, last).replaceAll('.', '') + text.substring(last);
  }
  final value = double.tryParse(text);
  if (value == null || value <= 0) return null;
  return value;
}
