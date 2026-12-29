import 'package:noa/l10n/app_localizations.dart';
import '../../features/state_of_mind/domain/state_of_mind_entry.dart';
import '../healthkit_bridge/healthkit_bridge.dart';
import 'health_app_source.dart';
import 'models/daily_environment_snapshot.dart';
import 'models/daily_recovery_snapshot.dart';
import 'models/external_day_intake.dart';
import 'models/in_bed_interval.dart';
import 'models/heart_rate_sample.dart';
import 'models/health_demographics.dart';
import 'models/sleep_record.dart';

/// Contrato agnóstico de integração com saúde.
/// A UI fala só com este facade; connectors (HealthKit / Samsung / HC) ficam atrás.
abstract class HealthService {
  /// Fonte ativa após [initialize].
  HealthAppSource get activeSource;

  /// True quando a UI deve explicar o caminho OEM → Health Connect.
  bool get shouldGuideToHealthConnect;

  /// Android: o app Samsung Health está instalado. Vale depois de [initialize].
  bool get samsungHealthInstalled;

  /// Android: a pessoa pode escolher entre Samsung Health e Health Connect.
  bool get offersSourceChoice;

  /// Android: por que o Samsung Health não conectou (null quando conectou ou
  /// não foi pedido). Vale depois de [initialize].
  String? get samsungStatus;

  /// Android: abre o Samsung Health (ou a loja). False fora do Android.
  Future<bool> openSamsungHealth();

  /// Android: volta a escolher a fonte agora (botão Tentar de novo, depois
  /// de abrir o Samsung Health). Sem efeito fora do Android.
  Future<void> retrySource();

  /// Android: aparelho, versões e o último erro do Samsung Health, para a
  /// pessoa copiar e mandar. Vazio fora do Android.
  Future<Map<String, Object?>> sourceDiagnostics();

  Future<void> initialize();

  /// Permissões do connector ativo (e fallback, se houver).
  Future<bool> requestPermissions();

  Future<bool> hasPermissions();

  /// Agenda de medicação do Health. Lista vazia sem permissão ou fora do iOS.
  Future<bool> isMedicationsApiAvailable();

  Future<List<HealthKitMedicationInfo>> readMedications();

  /// Pede à pessoa quais remédios do app de saúde o Lumen pode ler.
  Future<bool> requestMedicationsAccess();

  Future<List<HealthKitDoseEvent>> readDoseEvents({
    required String appleConceptId,
    required DateTime start,
    required DateTime end,
  });

  Future<List<SleepRecord>> getSleepHistory({
    int days = 7,
    bool withHeartRate = true,
  });

  Future<SleepRecord?> getLastNightSleep();

  Future<List<SleepRecord>> syncFromHealth({int days = 14});

  /// Tempo "Na cama" do iPhone, só para o dia do Lumen saber quando a
  /// pessoa foi dormir e acordou. Sem leitura: lista vazia.
  Future<List<InBedInterval>> getInBedIntervals({int days = 3});

  /// Amostras de FC no intervalo (J3, picos depois da dose). Sem permissão
  /// ou sem leitura: lista vazia, nunca valor inventado.
  Future<List<HeartRateSample>> getHeartRateSamples({
    required DateTime start,
    required DateTime end,
  });

  /// Histórico diário de HRV, FC em repouso, passos e exercício.
  Future<List<DailyRecoverySnapshot>> getRecoveryHistory({int days = 14});

  /// Histórico de ambiente (luz do dia + áudio). iOS via bridge; Android vazio.
  Future<List<DailyEnvironmentSnapshot>> getEnvironmentHistory({int days = 14});

  /// Altura, peso, sexo biológico e data de nascimento do app de saúde.
  /// Campo sem permissão ou sem registro volta nulo.
  Future<HealthDemographics> readDemographics();

  /// Espelha State of Mind no Apple Health (iOS 18+). No-op no Android.
  Future<bool> writeStateOfMind(StateOfMindEntry entry);

  /// Lê amostras de State of Mind do Apple Health (iOS 18+).
  Future<List<StateOfMindEntry>> getStateOfMindHistory({int days = 14});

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

  String sourceName(AppLocalizations l10n);
}
