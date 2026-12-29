import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/unstuck_repository.dart';
import '../data/unstuck_steps_repository.dart';
import '../domain/unstuck_context.dart';
import '../domain/unstuck_own_steps.dart';
import '../domain/unstuck_session.dart';

final unstuckRepositoryProvider = Provider<UnstuckRepository>((ref) {
  return UnstuckRepository(ref.watch(sharedPreferencesProvider));
});

/// Aberturas do Des-Trava guardadas no aparelho. Recarrega com `invalidate`.
final unstuckSessionsProvider = Provider<List<UnstuckSession>>((ref) {
  return ref.watch(unstuckRepositoryProvider).readSync();
});

final unstuckStepsRepositoryProvider = Provider<UnstuckStepsRepository>((ref) {
  return UnstuckStepsRepository(ref.watch(sharedPreferencesProvider));
});

/// Passos escritos pela pessoa, só das situações que têm algum. Recarrega com
/// `invalidate`.
final unstuckOwnStepsProvider = Provider<Map<UnstuckContext, UnstuckOwnSteps>>((
  ref,
) {
  return ref.watch(unstuckStepsRepositoryProvider).readSync();
});

/// Relógio do minuto do Des-Trava. O teste põe o tempo falso aqui.
final unstuckClockProvider = Provider<DateTime Function()>((ref) {
  return DateTime.now;
});
