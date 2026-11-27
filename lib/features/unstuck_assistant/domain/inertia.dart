/// Limiar de inércia motora (GDD §9.4): menos de 2.000 passos.
const inertiaStepsThreshold = 2000;

/// Aviso de inércia (I6): passos lidos do app de saúde abaixo do limiar
/// depois das 14 h. Sem leitura de passos, sem aviso.
bool showInertiaNudge({required int? steps, required DateTime now}) {
  if (steps == null) return false;
  return now.hour >= 14 && steps < inertiaStepsThreshold;
}
