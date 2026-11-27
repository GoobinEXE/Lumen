import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/unstuck_repository.dart';
import '../domain/unstuck_session.dart';

final unstuckRepositoryProvider = Provider<UnstuckRepository>((ref) {
  return UnstuckRepository(ref.watch(sharedPreferencesProvider));
});

/// Aberturas do Des-Trava guardadas no aparelho. Recarrega com `invalidate`.
final unstuckSessionsProvider = Provider<List<UnstuckSession>>((ref) {
  return ref.watch(unstuckRepositoryProvider).readSync();
});
