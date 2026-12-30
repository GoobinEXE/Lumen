/// Passos 1 e 2 que a pessoa escreveu para uma situação do Des-Trava. Texto
/// vazio usa o passo do Lumen; o passo 3 é sempre o minuto com timer.
class UnstuckOwnSteps {
  UnstuckOwnSteps({String first = '', String second = ''})
    : first = clean(first),
      second = clean(second);

  /// Uma instrução curta, que ainda se lê no meio da trava.
  static const maxLength = 120;

  final String first;
  final String second;

  bool get isEmpty => first.isEmpty && second.isEmpty;

  /// Tira as pontas e junta quebras de linha coladas num espaço só.
  static String clean(String raw) => raw.trim().replaceAll(RegExp(r'\s+'), ' ');

  Map<String, dynamic> toMap() => {
    if (first.isNotEmpty) 'first': first,
    if (second.isNotEmpty) 'second': second,
  };

  factory UnstuckOwnSteps.fromMap(Object? raw) {
    if (raw is! Map) return UnstuckOwnSteps();
    String text(Object? value) => value is String ? value : '';
    return UnstuckOwnSteps(
      first: text(raw['first']),
      second: text(raw['second']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is UnstuckOwnSteps &&
      other.first == first &&
      other.second == second;

  @override
  int get hashCode => Object.hash(first, second);
}
