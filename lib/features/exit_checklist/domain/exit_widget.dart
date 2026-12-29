import 'dart:convert';

import '../../../core/time/civil_day.dart';
import '../../../core/time/lumen_day.dart';
import 'exit_checklist.dart';

/// Itens do widget da tela de início: ordem escolhida e quais ficam de fora.
class ExitWidgetConfig {
  ExitWidgetConfig({
    List<ExitItem> order = const [],
    Set<ExitItem> hidden = const {},
  }) : order = List.unmodifiable({...order, ...ExitItem.values}),
       // Nunca um widget sem item: tudo escondido vale como nada escondido.
       hidden = Set.unmodifiable(
         hidden.length >= ExitItem.values.length ? const <ExitItem>{} : hidden,
       );

  /// Todos os itens, na ordem da pessoa. Item novo do app entra no fim.
  final List<ExitItem> order;
  final Set<ExitItem> hidden;

  /// O que aparece no widget, na ordem.
  List<ExitItem> get visible => [
    for (final item in order)
      if (!hidden.contains(item)) item,
  ];

  bool isVisible(ExitItem item) => !hidden.contains(item);

  /// O último item visível não sai.
  bool canHide(ExitItem item) => isVisible(item) && visible.length > 1;

  ExitWidgetConfig setVisible(ExitItem item, bool value) {
    if (!value && !canHide(item)) return this;
    return ExitWidgetConfig(
      order: order,
      hidden: value ? ({...hidden}..remove(item)) : {...hidden, item},
    );
  }

  /// Move o item de [from] para a posição final [to].
  ExitWidgetConfig move(int from, int to) {
    final next = [...order];
    next.insert(to, next.removeAt(from));
    return ExitWidgetConfig(order: next, hidden: hidden);
  }

  Map<String, dynamic> toMap() => {
    'order': [for (final item in order) item.name],
    'hidden': [for (final item in hidden) item.name],
  };

  static ExitWidgetConfig fromMap(Object? raw) {
    if (raw is! Map) return ExitWidgetConfig();
    return ExitWidgetConfig(
      order: _items(raw['order']),
      hidden: _items(raw['hidden']).toSet(),
    );
  }

  static List<ExitItem> _items(Object? raw) => [
    if (raw is List)
      for (final name in raw)
        for (final item in ExitItem.values)
          if (item.name == name) item,
  ];
}

/// Toque num item do widget, guardado pelo lado nativo com o app fechado.
/// Diz como o item ficou, e não "inverter": aplicar de novo dá no mesmo.
class ExitWidgetTap {
  const ExitWidgetTap({
    required this.seq,
    required this.item,
    required this.checked,
    required this.at,
  });

  /// Número crescente dado pelo lado nativo; é a ordem dos toques.
  final int seq;

  /// `null` para um item que esta versão não conhece.
  final ExitItem? item;
  final bool checked;
  final DateTime at;

  static ExitWidgetTap? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final seq = raw['seq'];
    final at = raw['at'];
    final checked = raw['checked'];
    if (seq is! int || at is! int || checked is! bool) return null;
    return ExitWidgetTap(
      seq: seq,
      item: ExitItem.values.where((i) => i.name == raw['item']).firstOrNull,
      checked: checked,
      at: DateTime.fromMillisecondsSinceEpoch(at),
    );
  }
}

/// Aplica os toques em ordem sobre [state]. Fica de fora o toque de outro dia
/// do Lumen e o que é mais antigo que a última mudança do mesmo item.
/// Devolve o próprio [state] quando nada muda.
ExitChecklistState applyExitWidgetTaps(
  ExitChecklistState state,
  List<ExitWidgetTap> taps, {
  required DateTime Function(DateTime moment) dayOf,
}) {
  var next = state;
  final ordered = [...taps]..sort((a, b) => a.seq.compareTo(b.seq));
  for (final tap in ordered) {
    final item = tap.item;
    if (item == null || dayOf(tap.at) != state.day) continue;
    final last = next.changedAt[item];
    if (last != null && !tap.at.isAfter(last)) continue;
    next = next.mark(item, checked: tap.checked, at: tap.at);
  }
  return next;
}

/// Um item como o widget mostra.
class ExitWidgetSnapshotItem {
  const ExitWidgetSnapshotItem({
    required this.item,
    required this.label,
    required this.checked,
    this.changedAt,
  });

  final ExitItem item;
  final String label;
  final bool checked;
  final DateTime? changedAt;
}

/// Tudo o que o widget precisa para se desenhar sozinho, com o app fechado.
/// Os textos vão prontos no idioma ativo.
class ExitWidgetSnapshot {
  const ExitWidgetSnapshot({
    required this.day,
    required this.dayStart,
    required this.resetAt,
    required this.cutoffMinutes,
    required this.items,
    required this.title,
    required this.counts,
    required this.checkedLabel,
    required this.uncheckedLabel,
  });

  /// Janela do dia [day] em que as marcações valem. O dia começa no despertar
  /// lido desta madrugada ou no corte do relógio, e pode virar no corte do dia
  /// seguinte: daí em diante o widget aparece vazio.
  factory ExitWidgetSnapshot.of({
    required ExitChecklistState state,
    required ExitWidgetConfig config,
    required LumenDayClock clock,
    required String Function(ExitItem item) labelOf,
    required String title,
    required String Function(int checked, int total) countOf,
    required String checkedLabel,
    required String uncheckedLabel,
  }) {
    final items = config.visible;
    final wake = clock.lastSleep;
    final wokeToday =
        wake != null &&
        wake.duration >= LumenDayClock.minMainSleep &&
        isSameCivilDay(wake.wake, state.day);
    return ExitWidgetSnapshot(
      day: state.day,
      dayStart: wokeToday ? wake.wake : clock.windowStart(state.day),
      resetAt: clock.windowEnd(state.day),
      cutoffMinutes: clock.cutoffMinutes,
      items: [
        for (final item in items)
          ExitWidgetSnapshotItem(
            item: item,
            label: labelOf(item),
            checked: state.checked.contains(item),
            changedAt: state.changedAt[item],
          ),
      ],
      title: title,
      counts: [
        for (var n = 0; n <= items.length; n++) countOf(n, items.length),
      ],
      checkedLabel: checkedLabel,
      uncheckedLabel: uncheckedLabel,
    );
  }

  final DateTime day;
  final DateTime dayStart;
  final DateTime resetAt;
  final int cutoffMinutes;
  final List<ExitWidgetSnapshotItem> items;
  final String title;

  /// Texto da contagem para 0, 1, 2… itens marcados.
  final List<String> counts;
  final String checkedLabel;
  final String uncheckedLabel;

  int get checkedCount => items.where((item) => item.checked).length;

  /// Título do widget médio e do grande: com tudo marcado, vira a resposta.
  String get headline => checkedCount == items.length ? counts.last : title;

  String toJson() => jsonEncode({
    'day': exitDayKey(day),
    'dayStart': dayStart.millisecondsSinceEpoch,
    'resetAt': resetAt.millisecondsSinceEpoch,
    'cutoffMinutes': cutoffMinutes,
    'title': title,
    'counts': counts,
    'checkedLabel': checkedLabel,
    'uncheckedLabel': uncheckedLabel,
    'items': [
      for (final item in items)
        {
          'id': item.item.name,
          'label': item.label,
          'checked': item.checked,
          'changedAt': item.changedAt?.millisecondsSinceEpoch ?? 0,
        },
    ],
  });
}
