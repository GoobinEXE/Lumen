import 'package:flutter/foundation.dart';

/// Leva o toque numa notificação (remédio, tarefa, check-in ou consulta)
/// até a aba certa.
///
/// Cada bus é um contador: só um valor novo abre a aba. Um contador já
/// acima de zero na criação é um toque que chegou antes do shell montar
/// (app aberto pela notificação); [start] devolve esse pedido para o shell
/// atender depois do primeiro frame. Toques repetidos dentro de [debounce]
/// abrem a aba uma vez só.
class ShellNotificationRouter {
  ShellNotificationRouter({
    required ValueListenable<int> medications,
    required ValueListenable<int> routine,
    required this.onOpenMedications,
    required this.onOpenRoutine,
    ValueListenable<int>? clinical,
    this.onOpenClinical,
    this.debounce = const Duration(seconds: 2),
    DateTime Function()? clock,
  }) : _medications = medications,
       _routine = routine,
       _clinical = clinical,
       _clock = clock ?? DateTime.now;

  final ValueListenable<int> _medications;
  final ValueListenable<int> _routine;
  final ValueListenable<int>? _clinical;
  final VoidCallback onOpenMedications;
  final VoidCallback onOpenRoutine;

  /// Pasta clínica, aberta pelo aviso de consulta.
  final VoidCallback? onOpenClinical;
  final Duration debounce;
  final DateTime Function() _clock;

  int _seenMedications = 0;
  int _seenRoutine = 0;
  int _seenClinical = 0;
  DateTime? _lastMedications;
  DateTime? _lastRoutine;
  DateTime? _lastClinical;
  bool _started = false;

  /// Passa a ouvir os buses. Devolve os pedidos que chegaram antes.
  ({bool medications, bool routine, bool clinical}) start() {
    assert(!_started, 'ShellNotificationRouter.start chamado duas vezes');
    _started = true;
    _seenMedications = _medications.value;
    _seenRoutine = _routine.value;
    _seenClinical = _clinical?.value ?? 0;
    _medications.addListener(_onMedications);
    _routine.addListener(_onRoutine);
    _clinical?.addListener(_onClinical);
    return (
      medications: _seenMedications > 0,
      routine: _seenRoutine > 0,
      clinical: _seenClinical > 0,
    );
  }

  void dispose() {
    if (!_started) return;
    _medications.removeListener(_onMedications);
    _routine.removeListener(_onRoutine);
    _clinical?.removeListener(_onClinical);
    _started = false;
  }

  /// Abre Remédios, salvo se já abriu há menos de [debounce].
  void openMedications() {
    final now = _clock();
    if (_recent(_lastMedications, now)) return;
    _lastMedications = now;
    onOpenMedications();
  }

  /// Abre o Dia, salvo se já abriu há menos de [debounce].
  void openRoutine() {
    final now = _clock();
    if (_recent(_lastRoutine, now)) return;
    _lastRoutine = now;
    onOpenRoutine();
  }

  /// Abre a Pasta clínica, salvo se já abriu há menos de [debounce].
  void openClinical() {
    final open = onOpenClinical;
    if (open == null) return;
    final now = _clock();
    if (_recent(_lastClinical, now)) return;
    _lastClinical = now;
    open();
  }

  bool _recent(DateTime? last, DateTime now) =>
      last != null && now.difference(last) < debounce;

  void _onMedications() {
    final next = _medications.value;
    if (next == _seenMedications) return;
    _seenMedications = next;
    openMedications();
  }

  void _onClinical() {
    final next = _clinical?.value ?? 0;
    if (next == _seenClinical) return;
    _seenClinical = next;
    openClinical();
  }

  void _onRoutine() {
    final next = _routine.value;
    if (next == _seenRoutine) return;
    _seenRoutine = next;
    openRoutine();
  }
}
