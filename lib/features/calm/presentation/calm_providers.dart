import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../data/calm_repository.dart';
import '../domain/calm_session.dart';
import '../domain/calm_settings.dart';
import '../service/calm_launcher.dart';

final calmRepositoryProvider = Provider<CalmRepository>((ref) {
  return CalmRepository(ref.watch(sharedPreferencesProvider));
});

/// Sessões guardadas no aparelho. Recarrega com `invalidate`.
final calmSessionsProvider = Provider<List<CalmSession>>((ref) {
  return ref.watch(calmRepositoryProvider).readSync();
});

class CalmSettingsNotifier extends Notifier<CalmSettings> {
  @override
  CalmSettings build() => ref.watch(calmRepositoryProvider).readSettings();

  Future<void> change(CalmSettings next) {
    state = next;
    return ref.read(calmRepositoryProvider).saveSettings(next);
  }
}

final calmSettingsProvider =
    NotifierProvider<CalmSettingsNotifier, CalmSettings>(
      CalmSettingsNotifier.new,
    );

final calmLauncherProvider = Provider<CalmLauncher>((ref) {
  return const CalmLauncher();
});

/// Relógio das contagens. O teste põe o tempo falso aqui.
final calmClockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
