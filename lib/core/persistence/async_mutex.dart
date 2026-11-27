import 'package:flutter/foundation.dart';

/// Fila serializada de futures — uma ação só começa depois da anterior.
///
/// Compartilhar a mesma instância entre UI e handlers de notificação evita
/// RMW concorrente em SharedPreferences.
class AsyncMutex {
  Future<void> _tail = Future<void>.value();

  Future<T> synchronized<T>(Future<T> Function() action) {
    final next = _tail.then((_) => action());
    _tail = next.then((_) {}, onError: (_) {});
    return next;
  }

  void _restart() => _tail = Future<void>.value();
}

/// Locks process-wide por domínio de persistência.
class PersistenceLocks {
  PersistenceLocks._();

  static final AsyncMutex medications = AsyncMutex();
  static final AsyncMutex tasks = AsyncMutex();
  static final AsyncMutex mood = AsyncMutex();
  static final AsyncMutex routine = AsyncMutex();
  static final AsyncMutex syncLedger = AsyncMutex();
  static final AsyncMutex careContacts = AsyncMutex();

  /// Listas pequenas da prótese do dia (Des-Trava, gastos, saída, ciclo).
  static final AsyncMutex dayTools = AsyncMutex();

  /// Ler o contador de copos já enviados ao app de saúde, escrever e gravar
  /// o novo total, sem dois toques escreverem o mesmo copo.
  static final AsyncMutex healthWater = AsyncMutex();

  /// Cada teste de widget roda numa zona de tempo falso, e a cauda criada numa
  /// zona encerrada não anda mais. O teste que espera uma gravação recomeça as
  /// filas na própria zona.
  @visibleForTesting
  static void restartForTest() {
    for (final lock in [
      medications,
      tasks,
      mood,
      routine,
      syncLedger,
      careContacts,
      dayTools,
      healthWater,
    ]) {
      lock._restart();
    }
  }
}
