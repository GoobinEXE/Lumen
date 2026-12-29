import 'package:noa/l10n/app_localizations.dart';

import '../../../features/state_of_mind/domain/state_of_mind_entry.dart';
import '../../healthkit_bridge/healthkit_bridge.dart';
import '../../samsung_health_bridge/samsung_health_bridge.dart';
import '../health_app_connector.dart';
import '../health_app_source.dart';
import '../health_capability.dart';
import '../models/daily_environment_snapshot.dart';
import '../models/daily_recovery_snapshot.dart';
import '../models/external_day_intake.dart';
import '../models/in_bed_interval.dart';
import '../models/heart_rate_sample.dart';
import '../models/health_demographics.dart';
import '../models/sleep_record.dart';

/// Connector Samsung Health Data SDK.
///
/// Declara as capabilities do DD cobertas pelo Data SDK. HRV e outros gaps
/// ficam de fora de [supportedCapabilities] para o facade cair no Health Connect.
class SamsungHealthConnector implements HealthAppConnector {
  SamsungHealthConnector({SamsungHealthBridge? bridge})
    : _bridge = bridge ?? SamsungHealthBridge();

  final SamsungHealthBridge _bridge;

  bool _sdkReady = false;

  /// O Data SDK 1.1.0 lê sono com estágios, passos, exercício e perfil.
  /// FC de repouso, HRV e a escrita (sem parceria Samsung) vêm do Health
  /// Connect pelo fallback do facade.
  static const Set<HealthCapability> _capabilities = {
    HealthCapability.sleep,
    HealthCapability.steps,
    HealthCapability.exercise,
    HealthCapability.demographics,
  };

  @override
  HealthAppSource get source => HealthAppSource.samsungHealth;

  @override
  Set<HealthCapability> get supportedCapabilities {
    if (!_sdkReady) return const {};
    return _capabilities;
  }

  @override
  Future<bool> isAvailable() => _bridge.isAvailable();

  /// Conecta o SDK, se ele estiver no app, e diz se dá para ler por aqui.
  Future<bool> isReady() async {
    if (!_sdkReady) await initialize();
    return _sdkReady;
  }

  /// Abre o Samsung Health, ou a loja quando ele falta.
  Future<bool> openApp() => _bridge.openApp();

  /// Por que a conexão falhou, para a tela explicar (ver [SamsungHealthBridge.status]).
  Future<String> status() => _bridge.status();

  /// Dados técnicos da última tentativa (ver [SamsungHealthBridge.diagnostics]).
  Future<Map<String, Object?>> diagnostics() => _bridge.diagnostics();

  /// Uma tentativa de conexão com o tempo e o modo dados. [force] tenta o SDK
  /// mesmo sem o pacote visível para o sistema.
  Future<bool> connect({required Duration timeout, bool force = false}) async {
    final linked = await _bridge.isSdkLinked();
    if (!linked) {
      _sdkReady = false;
      return false;
    }
    _sdkReady = await _bridge.connect(timeout: timeout, force: force);
    return _sdkReady;
  }

  @override
  Future<void> initialize() async {
    final linked = await _bridge.isSdkLinked();
    if (!linked) {
      _sdkReady = false;
      return;
    }
    _sdkReady = await _bridge.connect();
  }

  @override
  Future<bool> requestPermissions() async {
    if (!_sdkReady) {
      await initialize();
    }
    if (!_sdkReady) return false;
    return _bridge.requestPermissions();
  }

  @override
  Future<bool> hasPermissions() async {
    if (!_sdkReady) return false;
    return _bridge.hasPermissions();
  }

  @override
  Future<List<SleepRecord>> getSleepHistory({
    int days = 7,
    bool withHeartRate = true,
  }) async {
    if (!_sdkReady) return const [];
    return _bridge.readSleep(days: days);
  }

  /// "Na cama" é do iPhone; no Android o sinal vem da detecção de sono.
  @override
  Future<List<InBedInterval>> getInBedIntervals({int days = 3}) async =>
      const [];

  /// O Data SDK não expõe a série de FC aqui; a fachada lê do Health Connect.
  @override
  Future<List<HeartRateSample>> getHeartRateSamples({
    required DateTime start,
    required DateTime end,
  }) async => const [];

  @override
  Future<List<DailyRecoverySnapshot>> getRecoveryHistory({
    int days = 14,
  }) async {
    if (!_sdkReady) return const [];
    return _bridge.readRecovery(days: days);
  }

  @override
  Future<List<DailyEnvironmentSnapshot>> getEnvironmentHistory({
    int days = 14,
  }) async => const [];

  @override
  Future<HealthDemographics> readDemographics() async {
    if (!_sdkReady) return HealthDemographics.empty;
    return _bridge.readDemographics();
  }

  /// O Data SDK não lê água de outros apps aqui; a fachada lê do Health
  /// Connect.
  @override
  Future<ExternalDayIntake> getExternalDayIntake(DateTime day) async =>
      ExternalDayIntake.empty;

  @override
  Future<bool> writeWaterIntake({
    required DateTime when,
    required double liters,
  }) async {
    if (!_sdkReady) return false;
    return _bridge.writeWater(when: when, liters: liters);
  }

  @override
  Future<bool> writeMindfulnessSession({
    required DateTime start,
    required DateTime end,
  }) async {
    if (!_sdkReady) return false;
    return _bridge.writeMindfulnessExercise(start: start, end: end);
  }

  @override
  Future<bool> writeStateOfMind(StateOfMindEntry entry) async => false;

  @override
  Future<List<StateOfMindEntry>> getStateOfMindHistory({int days = 14}) async =>
      const [];

  @override
  Future<bool> isMedicationsApiAvailable() async => false;

  @override
  Future<List<HealthKitMedicationInfo>> readMedications() async => const [];

  @override
  Future<bool> requestMedicationsAccess() async => false;

  @override
  Future<List<HealthKitDoseEvent>> readDoseEvents({
    required String appleConceptId,
    required DateTime start,
    required DateTime end,
  }) async => const [];

  @override
  String sourceName(AppLocalizations l10n) => l10n.healthSourceSamsung;
}
