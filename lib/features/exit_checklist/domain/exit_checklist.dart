/// Itens do "Cadê minhas coisas?" (VIS02). Ordem fixa: a mão aprende o lugar.
enum ExitItem { keys, wallet, phone, headphones, medication, glasses }

/// Marcações do checklist de saída num dia civil. Vira o dia, zera.
class ExitChecklistState {
  const ExitChecklistState({required this.day, this.checked = const {}});

  final DateTime day;
  final Set<ExitItem> checked;

  bool get allChecked => checked.length == ExitItem.values.length;

  /// Estado valendo para [now]: um registro de outro dia volta vazio.
  ExitChecklistState forDay(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    if (day == today) return this;
    return ExitChecklistState(day: today);
  }

  ExitChecklistState toggle(ExitItem item) {
    final next = Set<ExitItem>.from(checked);
    if (!next.remove(item)) next.add(item);
    return ExitChecklistState(day: day, checked: next);
  }

  Map<String, dynamic> toMap() => {
    'day':
        '${day.year.toString().padLeft(4, '0')}-'
        '${day.month.toString().padLeft(2, '0')}-'
        '${day.day.toString().padLeft(2, '0')}',
    'checked': [for (final item in checked) item.name],
  };

  static ExitChecklistState? fromMap(Map<String, dynamic> map) {
    final day = DateTime.tryParse('${map['day']}');
    if (day == null) return null;
    final raw = map['checked'];
    return ExitChecklistState(
      day: DateTime(day.year, day.month, day.day),
      checked: {
        if (raw is List)
          for (final name in raw)
            for (final item in ExitItem.values)
              if (item.name == name) item,
      },
    );
  }
}
