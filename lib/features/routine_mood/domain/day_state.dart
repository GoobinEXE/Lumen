import 'routine_snapshot.dart';

/// O que o Dia grava no toque: copos de água e o título do Foco do dia.
typedef DayState = ({int waterGlasses, String mainFocusAnchor});

/// Água e Foco do dia a partir dos registros de um dia civil. Com registro do
/// dia, vale o dele. Sem ele (dia gravado antes do registro existir), a água
/// é o maior total entre os cards e o Foco vem do último card.
DayState dayStateFrom(List<RoutineSnapshot> snapshots) {
  for (final snapshot in snapshots) {
    if (snapshot.isDayState) {
      return (
        waterGlasses: snapshot.waterGlasses,
        mainFocusAnchor: snapshot.mainFocusAnchor.trim(),
      );
    }
  }
  if (snapshots.isEmpty) return (waterGlasses: 0, mainFocusAnchor: '');
  final water = snapshots
      .map((snapshot) => snapshot.waterGlasses)
      .reduce((a, b) => a > b ? a : b);
  return (
    waterGlasses: water,
    mainFocusAnchor: snapshots.last.mainFocusAnchor.trim(),
  );
}

/// Os cards do dia, sem o registro do dia.
List<RoutineSnapshot> routineCards(List<RoutineSnapshot> snapshots) => [
  for (final snapshot in snapshots)
    if (!snapshot.isDayState) snapshot,
];

/// Foco do dia que vai para um card: o título salvo, se ainda for o de uma
/// tarefa de hoje. Tarefa renomeada, apagada ou fora do período grava vazio.
String resolveDayFocus(String anchor, Iterable<String> todayTaskTitles) {
  final wanted = anchor.trim();
  if (wanted.isEmpty) return '';
  for (final title in todayTaskTitles) {
    if (title.trim() == wanted) return wanted;
  }
  return '';
}
