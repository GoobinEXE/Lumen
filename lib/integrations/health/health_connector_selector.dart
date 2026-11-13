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
  });

  final HealthAppConnector primary;
  final HealthAppConnector? fallback;

  /// App Samsung Health instalado no aparelho.
  final bool samsungInstalled;

  /// SDK da Samsung linkado e conectado: dá para ler pelo Samsung Health.
  final bool samsungReady;

  /// Motivo da falha quando a pessoa quis o Samsung Health e ele não conectou.
  final String? samsungStatus;
}

/// Escolhe o connector ativo: HealthKit (iOS); no Android, Samsung Health ou
/// Health Connect conforme a [HealthSourcePreference] e o que está pronto.
class HealthConnectorSelector {
  HealthConnectorSelector({
    AppleHealthKitConnector? apple,
    SamsungHealthConnector? samsung,
    HealthConnectConnector? healthConnect,
    TargetPlatform? platform,
    this.samsungTimeout = samsungConnectTimeout,
  }) : _apple = apple ?? AppleHealthKitConnector(),
       _samsung = samsung ?? SamsungHealthConnector(),
       _healthConnect = healthConnect ?? HealthConnectConnector(),
       _platform = platform ?? _currentPlatform();

  final AppleHealthKitConnector _apple;
  final SamsungHealthConnector _samsung;
  final HealthConnectConnector _healthConnect;

  /// Quanto esperar o Samsung Health responder (ver [samsungConnectTimeout]).
  final Duration samsungTimeout;
  final TargetPlatform? _platform;

  static TargetPlatform? _currentPlatform() {
    if (kIsWeb) return null;
    if (Platform.isIOS) return TargetPlatform.iOS;
    if (Platform.isAndroid) return TargetPlatform.android;
    return null;
  }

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
    // Só conecta o SDK quando a Samsung pode ser usada; escolher Health
    // Connect não abre o Samsung Health à toa.
    final wantsSamsung = preference != HealthSourcePreference.healthConnect;
    final ready = installed && wantsSamsung && await _samsungReady();

    if (ready) {
      return SelectedHealthConnectors(
        primary: _samsung,
        fallback: _healthConnect,
        samsungInstalled: true,
        samsungReady: true,
      );
    }
    return SelectedHealthConnectors(
      primary: _healthConnect,
      samsungInstalled: installed,
      samsungStatus: installed && wantsSamsung ? await _samsung.status() : null,
    );
  }

  /// Limite para o Samsung Health responder; passou, a fonte é o Health
  /// Connect e os cards não ficam esperando.
  static const Duration samsungConnectTimeout = Duration(seconds: 6);

  Future<bool> _samsungReady() async {
    try {
      return await _samsung.isReady().timeout(
            samsungTimeout,
            onTimeout: () => false,
          );
    } catch (_) {
      return false;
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
