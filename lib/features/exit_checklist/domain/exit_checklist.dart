/// Itens do "Cadê minhas coisas?" (VIS02). Ordem fixa: a mão aprende o lugar.
enum ExitItem { keys, wallet, phone, headphones, medication, glasses }

/// Marcações do checklist de saída num dia civil. Vira o dia, zera.
class ExitChecklistState {
  const ExitChecklistState({
    required this.day,
    this.checked = const {},
    this.changedAt = const {},
  });

  final DateTime day;
  final Set<ExitItem> checked;

  /// Hora da última marcação de cada item. Decide quem vale quando um toque
  /// do widget chega depois de uma mudança no app. Ausente no JSON antigo.
  final Map<ExitItem, DateTime> changedAt;

  bool get allChecked => checked.length == ExitItem.values.length;

  /// Estado valendo para [now]: um registro de outro dia volta vazio.
  ExitChecklistState forDay(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    if (day == today) return this;
    return ExitChecklistState(day: today);
  }

  ExitChecklistState toggle(ExitItem item, {DateTime? at}) =>
      mark(item, checked: !checked.contains(item), at: at ?? DateTime.now());

  /// Grava [item] como marcado ou não na hora [at]. A hora nunca anda para
  /// trás, mesmo se o relógio do aparelho voltar.
  ExitChecklistState mark(
    ExitItem item, {
    required bool checked,
    required DateTime at,
  }) {
    final next = Set<ExitItem>.from(this.checked);
    checked ? next.add(item) : next.remove(item);
    return ExitChecklistState(
      day: day,
      checked: next,
      changedAt: {...changedAt, item: _stamp(item, at)},
    );
  }

  /// Desmarca tudo na hora [at]; toque de widget mais antigo não volta.
  ExitChecklistState clear({required DateTime at}) => ExitChecklistState(
    day: day,
    changedAt: {for (final item in ExitItem.values) item: _stamp(item, at)},
  );

  DateTime _stamp(ExitItem item, DateTime at) {
    // Milissegundos: a mesma precisão do JSON e do lado nativo.
    final stamp = DateTime.fromMillisecondsSinceEpoch(
      at.millisecondsSinceEpoch,
    );
    final last = changedAt[item];
    if (last == null || stamp.isAfter(last)) return stamp;
    return last.add(const Duration(milliseconds: 1));
  }

  Map<String, dynamic> toMap() => {
    'day': exitDayKey(day),
    'checked': [for (final item in checked) item.name],
    if (changedAt.isNotEmpty)
      'changedAt': {
        for (final entry in changedAt.entries)
          entry.key.name: entry.value.millisecondsSinceEpoch,
      },
  };

  static ExitChecklistState? fromMap(Map<String, dynamic> map) {
    final day = DateTime.tryParse('${map['day']}');
    if (day == null) return null;
    final raw = map['checked'];
    final times = map['changedAt'];
    return ExitChecklistState(
      day: DateTime(day.year, day.month, day.day),
      checked: {
        if (raw is List)
          for (final name in raw)
            for (final item in ExitItem.values)
              if (item.name == name) item,
      },
      changedAt: {
        if (times is Map)
          for (final item in ExitItem.values)
            if (times[item.name] case final int ms)
              item: DateTime.fromMillisecondsSinceEpoch(ms),
      },
    );
  }
}

/// Dia como `yyyy-mm-dd`.
String exitDayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';
