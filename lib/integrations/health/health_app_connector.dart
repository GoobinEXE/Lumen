import 'package:noa/l10n/app_localizations.dart';

import '../../features/state_of_mind/domain/state_of_mind_entry.dart';
import '../healthkit_bridge/healthkit_bridge.dart';
import 'health_app_source.dart';
import 'health_capability.dart';
import 'models/daily_environment_snapshot.dart';
import 'models/daily_recovery_snapshot.dart';
import 'models/external_day_intake.dart';
import 'models/in_bed_interval.dart';
import 'models/heart_rate_sample.dart';
import 'models/health_demographics.dart';
import 'models/sleep_record.dart';

/// Contrato de integração com um app / SDK de saúde.
///
/// Cada OEM ou plataforma (HealthKit, Samsung Health, Health Connect) implementa
/// esta interface. A UI só fala com [HealthService], que escolhe o connector.
abstract class HealthAppConnector {
  HealthAppSource get source;

  Set<HealthCapability> get supportedCapabilities;

  Future<bool> isAvailable();

  Future<void> initialize();

  Future<bool> requestPermissions();

  Future<bool> hasPermissions();

  Future<List<SleepRecord>> getSleepHistory({
    int days = 7,
    bool withHeartRate = true,
  });

  /// Tempo "Na cama" do iPhone, só para o dia do Lumen saber quando a
  /// pessoa foi dormir e acordou. Sem leitura: lista vazia.
  Future<List<InBedInterval>> getInBedIntervals({int days = 3});

  /// Amostras de FC no intervalo (J3, picos depois da dose). Sem permissão
  /// ou sem leitura: lista vazia, nunca valor inventado.
  Future<List<HeartRateSample>> getHeartRateSamples({
    required DateTime start,
    required DateTime end,
  });

  Future<List<DailyRecoverySnapshot>> getRecoveryHistory({int days = 14});

  Future<List<DailyEnvironmentSnapshot>> getEnvironmentHistory({int days = 14});

  Future<HealthDemographics> readDemographics();

  /// Água e atenção plena que outros apps gravaram no app de saúde no dia
  /// de [day]. O que o Lumen gravou fica de fora. Sem permissão: vazio.
  Future<ExternalDayIntake> getExternalDayIntake(DateTime day);

  Future<bool> writeWaterIntake({
    required DateTime when,
    required double liters,
  });

  Future<bool> writeMindfulnessSession({
    required DateTime start,
    required DateTime end,
  });

  Future<bool> writeStateOfMind(StateOfMindEntry entry);

  Future<List<StateOfMindEntry>> getStateOfMindHistory({int days = 14});

  Future<bool> isMedicationsApiAvailable();

  Future<List<HealthKitMedicationInfo>> readMedications();

  Future<bool> requestMedicationsAccess();

  Future<List<HealthKitDoseEvent>> readDoseEvents({
    required String appleConceptId,
    required DateTime start,
    required DateTime end,
  });

  String sourceName(AppLocalizations l10n);
}

extension HealthAppConnectorX on HealthAppConnector {
  bool supports(HealthCapability capability) =>
      supportedCapabilities.contains(capability);
}
