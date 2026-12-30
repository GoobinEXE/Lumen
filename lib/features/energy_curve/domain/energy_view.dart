import 'package:noa/core/time/civil_day.dart';

import 'energy_period.dart';

/// Blocos da tela Energia e foco que a pessoa ordena e esconde. O gráfico
/// principal fica sempre no topo.
enum EnergyModule { summary, byHour, byWeekday, focusStates, sleep, checkIns }

/// Como a pessoa deixou a tela: ordem, blocos ocultos e último período.
class EnergyView {
  const EnergyView({
    this.order = EnergyModule.values,
    this.hidden = const {},
    this.periodKind = EnergyPeriodKind.day,
    this.customStart,
    this.customEnd,
  });

  final List<EnergyModule> order;
  final Set<EnergyModule> hidden;
  final EnergyPeriodKind periodKind;
  final DateTime? customStart;
  final DateTime? customEnd;

  bool isVisible(EnergyModule module) => !hidden.contains(module);

  EnergyView toggle(EnergyModule module) => _with(
    hidden: hidden.contains(module)
        ? ({...hidden}..remove(module))
        : {...hidden, module},
  );

  /// Põe [module] na posição [index] da ordem.
  EnergyView move(EnergyModule module, int index) {
    final next = [...order]..remove(module);
    return _with(order: next..insert(index.clamp(0, next.length), module));
  }

  EnergyView withPeriod(EnergyPeriod period) {
    final custom = period.kind == EnergyPeriodKind.custom;
    return EnergyView(
      order: order,
      hidden: hidden,
      periodKind: period.kind,
      customStart: custom ? period.start : customStart,
      customEnd: custom ? period.end : customEnd,
    );
  }

  /// Volta à ordem inicial com tudo à mostra. O período continua.
  EnergyView resetModules() =>
      _with(order: EnergyModule.values, hidden: const {});

  bool get hasDefaultModules =>
      hidden.isEmpty &&
      order.indexed.every((item) => item.$2 == EnergyModule.values[item.$1]);

  /// Período para abrir a tela: o último tipo escolhido, na data de hoje. O
  /// intervalo escolhido à mão volta com as próprias datas.
  EnergyPeriod periodFor(DateTime today, {int firstWeekday = DateTime.monday}) {
    final start = customStart;
    final end = customEnd;
    return switch (periodKind) {
      EnergyPeriodKind.week => EnergyPeriod.week(
        today,
        firstWeekday: firstWeekday,
      ),
      EnergyPeriodKind.month => EnergyPeriod.month(today),
      EnergyPeriodKind.custom
          when start != null && end != null && !end.isAfter(today) =>
        EnergyPeriod.custom(start, end),
      _ => EnergyPeriod.day(today),
    };
  }

  EnergyView _with({List<EnergyModule>? order, Set<EnergyModule>? hidden}) =>
      EnergyView(
        order: order ?? this.order,
        hidden: hidden ?? this.hidden,
        periodKind: periodKind,
        customStart: customStart,
        customEnd: customEnd,
      );

  Map<String, dynamic> toMap() => {
    'order': [for (final module in order) module.name],
    'hidden': [for (final module in hidden) module.name],
    'period': periodKind.name,
    if (customStart != null) 'customStart': civilDayKey(customStart!),
    if (customEnd != null) 'customEnd': civilDayKey(customEnd!),
  };

  /// Módulo que esta versão não conhece é ignorado; módulo que o texto salvo
  /// não cita entra no fim, à mostra.
  factory EnergyView.fromMap(Map<String, dynamic> map) {
    Iterable<EnergyModule> modules(Object? raw) => [
      if (raw is List)
        for (final name in raw) ?EnergyModule.values.asNameMap()[name],
    ];
    DateTime? date(Object? raw) =>
        raw is String ? DateTime.tryParse(raw) : null;
    return EnergyView(
      order: {...modules(map['order']), ...EnergyModule.values}.toList(),
      hidden: modules(map['hidden']).toSet(),
      periodKind:
          EnergyPeriodKind.values.asNameMap()[map['period']] ??
          EnergyPeriodKind.day,
      customStart: date(map['customStart']),
      customEnd: date(map['customEnd']),
    );
  }
}
