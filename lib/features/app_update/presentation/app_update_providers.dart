import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../settings/domain/app_version.dart';
import '../data/app_update_repository.dart';
import '../domain/app_release.dart';
import '../service/app_distribution.dart';

/// Verdadeiro só no APK do site rodando no Android.
final appUpdateSupportedProvider = Provider<bool>(
  (ref) => AppDistribution.checksForUpdates,
);

/// Build instalado; sobrescrito nos testes.
final installedBuildProvider = Provider<int>((ref) => AppVersion.build);

final appUpdateRepositoryProvider = Provider<AppUpdateRepository>(
  (ref) => AppUpdateRepository(ref.watch(sharedPreferencesProvider)),
);

final appUpdateLauncherProvider = Provider<AppUpdateLauncher>(
  (ref) => const AppUpdateLauncher(),
);

/// Interruptor de Ajustes "Avisar quando sair versão nova".
final appUpdateEnabledProvider =
    StateNotifierProvider<AppUpdateEnabledNotifier, bool>(
      (ref) => AppUpdateEnabledNotifier(ref.watch(appUpdateRepositoryProvider)),
    );

class AppUpdateEnabledNotifier extends StateNotifier<bool> {
  AppUpdateEnabledNotifier(this._repo) : super(_repo.enabled);

  final AppUpdateRepository _repo;

  Future<void> set(bool value) async {
    state = value;
    await _repo.setEnabled(value);
  }
}

/// Versão nova a mostrar, ou nulo quando não há o que avisar.
class AppUpdateOffer {
  const AppUpdateOffer({required this.release, required this.status});

  final AppRelease release;
  final AppUpdateStatus status;

  bool get required => status == AppUpdateStatus.required;
}

/// Aviso do Início. Fora do APK do site, com o interruptor desligado, sem
/// versão nova ou com a versão dispensada, fica nulo. Erro de rede também
/// vira nulo: o aviso nunca atrapalha o resto da tela.
final appUpdateOfferProvider = FutureProvider<AppUpdateOffer?>((ref) async {
  if (!ref.watch(appUpdateSupportedProvider)) return null;
  if (!ref.watch(appUpdateEnabledProvider)) return null;
  final repo = ref.watch(appUpdateRepositoryProvider);
  final installed = ref.watch(installedBuildProvider);
  final AppRelease? release;
  try {
    release = await repo.latest();
  } catch (_) {
    return null;
  }
  if (release == null) return null;
  final status = release.statusFor(installed);
  if (status == AppUpdateStatus.upToDate) return null;
  if (status == AppUpdateStatus.available &&
      repo.dismissedBuild == release.build) {
    return null;
  }
  return AppUpdateOffer(release: release, status: status);
});
