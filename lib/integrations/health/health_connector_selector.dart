import 'dart:io';

import 'package:flutter/foundation.dart';

import 'connectors/apple_health_kit_connector.dart';
import 'connectors/health_connect_connector.dart';
import 'connectors/samsung_health_connector.dart';
import 'health_app_connector.dart';
import 'health_app_source.dart';
import 'health_source_preference.dart';

/// Par primary + fallback escolhido para a plataforma atual.
class SelectedHealthConnectors {
  const SelectedHealthConnectors({
    required this.primary,
    this.fallback,
    this.samsungInstalled = false,
    this.samsungReady = false,
    this.samsungStatus,
    this.samsungAttempts = 0,
  });

  final HealthAppConnector primary;
  final HealthAppConnector? fallback;

  /// App Samsung Health visível para o sistema. Falso não prova que ele
  /// falta: instalado por fora da loja, o pacote pode não aparecer.
  final bool samsungInstalled;

  /// SDK da Samsung linkado e conectado: dá para ler pelo Samsung Health.
  final bool samsungReady;

  /// Motivo da falha quando a pessoa quis o Samsung Health e ele não conectou.
  final String? samsungStatus;

  /// Quantas vezes o Lumen tentou conectar ao Samsung Health nesta escolha.
  final int samsungAttempts;
}

/// Quanto o Lumen insiste no Samsung Health antes de ler pelo Health Connect.
class SamsungConnectPolicy {
  const SamsungConnectPolicy({
    required this.attempts,
    this.pause = const Duration(milliseconds: 1500),
  });

  /// Tempo que o Android espera o Samsung Health em cada tentativa.
  final List<Duration> attempts;

  /// Intervalo entre uma tentativa e a seguinte.
  final Duration pause;

  /// Automático: uma tentativa curta, só com o app visível, para os cards
  /// não esperarem.
  static const SamsungConnectPolicy automatic = SamsungConnectPolicy(
    attempts: [Duration(seconds: 4)],
  );

  /// Samsung Health escolhido à mão: três tentativas, cada uma esperando
  /// mais. A primeira conexão acorda o Samsung Health, e celulares que
  /// seguram apps em segundo plano (comum fora da Samsung) demoram a liberar.
  /// Pior caso perto de 35 s, só quando ele não responde nunca.
  static const SamsungConnectPolicy preferred = SamsungConnectPolicy(
    attempts: [
      Duration(seconds: 6),
      Duration(seconds: 10),
      Duration(seconds: 15),
    ],
  );
}

/// Escolhe o connector ativo: HealthKit (iOS); no Android, Samsung Health ou
/// Health Connect conforme a [HealthSourcePreference] e o que está pronto.
///
/// Escolher o Samsung Health à mão tenta o SDK mesmo quando o pacote não
/// aparece para o sistema, com mais tempo e novas tentativas. O Health
/// Connect só vira a fonte depois disso, para os cards terem o que mostrar.
class HealthConnectorSelector {
  HealthConnectorSelector({
    AppleHealthKitConnector? apple,
    SamsungHealthConnector? samsung,
    HealthConnectConnector? healthConnect,
    TargetPlatform? platform,
    this.samsungTimeout,
    this.automaticPolicy = SamsungConnectPolicy.automatic,
    this.preferredPolicy = SamsungConnectPolicy.preferred,
    Future<void> Function(Duration)? delay,
  }) : _apple = apple ?? AppleHealthKitConnector(),
       _samsung = samsung ?? SamsungHealthConnector(),
       _healthConnect = healthConnect ?? HealthConnectConnector(),
       _platform = platform ?? _currentPlatform(),
       _delay = delay ?? Future<void>.delayed;

  final AppleHealthKitConnector _apple;
  final SamsungHealthConnector _samsung;
  final HealthConnectConnector _healthConnect;

  /// Limite do lado Dart para cada tentativa. Null: o tempo da tentativa mais
  /// [samsungDartMargin], para o Android responder primeiro com o motivo.
  final Duration? samsungTimeout;
  final SamsungConnectPolicy automaticPolicy;
  final SamsungConnectPolicy preferredPolicy;
  final Future<void> Function(Duration) _delay;
  final TargetPlatform? _platform;

  /// Folga do Dart sobre o tempo do Android em cada tentativa.
  static const Duration samsungDartMargin = Duration(seconds: 2);

  static TargetPlatform? _currentPlatform() {
    if (kIsWeb) return null;
    if (Platform.isIOS) return TargetPlatform.iOS;
    if (Platform.isAndroid) return TargetPlatform.android;
    return null;
  }

  /// Falhas em que tentar de novo pode dar certo. As outras (sem liberação,
  /// versão antiga, configuração pendente) pedem uma ação da pessoa.
  static bool isRetryableStatus(String? status) =>
      status == null ||
      status == 'timeout' ||
      status == 'error' ||
      status == 'unknown';

  Future<SelectedHealthConnectors> resolve({
    HealthSourcePreference preference = HealthSourcePreference.automatic,
  }) async {
    if (_platform == TargetPlatform.iOS) {
      return SelectedHealthConnectors(primary: _apple);
    }
    if (_platform != TargetPlatform.android) {
      return SelectedHealthConnectors(primary: _healthConnect);
    }

    final installed = await _samsung.isAvailable();
    if (preference == HealthSourcePreference.healthConnect) {
      // Escolher Health Connect não abre o Samsung Health à toa.
      return SelectedHealthConnectors(
        primary: _healthConnect,
        samsungInstalled: installed,
      );
    }

    final chosen = preference == HealthSourcePreference.samsungHealth;
    if (!chosen && !installed) {
      return SelectedHealthConnectors(primary: _healthConnect);
    }

    final outcome = await _connectSamsung(
      chosen ? preferredPolicy : automaticPolicy,
      force: chosen,
    );
    if (outcome.ready) {
      return SelectedHealthConnectors(
        primary: _samsung,
        fallback: _healthConnect,
        samsungInstalled: true,
        samsungReady: true,
        samsungStatus: 'ready',
        samsungAttempts: outcome.attempts,
      );
    }
    return SelectedHealthConnectors(
      primary: _healthConnect,
      samsungInstalled: installed,
      samsungStatus: outcome.status,
      samsungAttempts: outcome.attempts,
    );
  }

  Future<({bool ready, String status, int attempts})> _connectSamsung(
    SamsungConnectPolicy policy, {
    required bool force,
  }) async {
    var status = 'unknown';
    var attempts = 0;
    for (final wait in policy.attempts) {
      if (attempts > 0) await _delay(policy.pause);
      attempts++;
      var dartTimedOut = false;
      bool ok;
      try {
        ok = await _samsung
            .connect(timeout: wait, force: force)
            .timeout(
              samsungTimeout ?? wait + samsungDartMargin,
              onTimeout: () {
                dartTimedOut = true;
                return false;
              },
            );
      } catch (_) {
        ok = false;
      }
      if (ok) return (ready: true, status: 'ready', attempts: attempts);
      // Sem resposta nem do Android, o status nativo é o da tentativa velha.
      status = dartTimedOut ? 'timeout' : await _safeStatus();
      if (!isRetryableStatus(status)) break;
    }
    return (ready: false, status: status, attempts: attempts);
  }

  Future<String> _safeStatus() async {
    try {
      return await _samsung.status();
    } catch (_) {
      return 'error';
    }
  }

  /// Dados técnicos da última tentativa com o Samsung Health.
  Future<Map<String, Object?>> samsungDiagnostics() async {
    if (_platform != TargetPlatform.android) return const {};
    try {
      return await _samsung.diagnostics();
    } catch (_) {
      return const {};
    }
  }

  /// Connector usado antes de resolver a fonte (rótulo dos cards).
  HealthAppConnector get platformDefault =>
      _platform == TargetPlatform.iOS ? _apple : _healthConnect;

  /// Abre o Samsung Health para atualizar ou terminar a configuração.
  Future<bool> openSamsungHealth() => _samsung.openApp();

  /// A pessoa escolhe a fonte de saúde só no Android.
  bool get offersSourceChoice => _platform == TargetPlatform.android;

  /// Fontes que a pessoa pode escolher no Android.
  static List<HealthAppSource> androidChoices({
    required bool samsungInstalled,
  }) {
    return [
      if (samsungInstalled) HealthAppSource.samsungHealth,
      HealthAppSource.healthConnect,
    ];
  }
}
