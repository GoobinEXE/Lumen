import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/integrations/health/connectors/health_connect_connector.dart';
import 'package:noa/integrations/health/connectors/samsung_health_connector.dart';
import 'package:noa/integrations/health/facade_health_service.dart';
import 'package:noa/integrations/health/health_app_connector.dart';
import 'package:noa/integrations/health/health_app_source.dart';
import 'package:noa/integrations/health/health_capability.dart';
import 'package:noa/integrations/health/health_connector_selector.dart';
import 'package:noa/integrations/health/health_source_preference.dart';
import 'package:noa/integrations/samsung_health_bridge/samsung_health_bridge.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart' show Locale;

/// Ponte fake: o canal real só existe no Android.
class _FakeBridge extends SamsungHealthBridge {
  _FakeBridge({
    required this.installed,
    required this.linked,
    required this.connects,
    this.statusValue = 'ready',
  });

  final bool installed;
  final bool linked;
  final bool connects;
  final String statusValue;
  int connectCalls = 0;

  @override
  Future<bool> isAvailable() async => installed;

  @override
  Future<bool> isSdkLinked() async => linked;

  /// Quando definido, o connect nunca responde (Samsung Health travado).
  bool hangs = false;

  @override
  Future<bool> connect() async {
    connectCalls++;
    if (hangs) return Completer<bool>().future;
    return connects;
  }

  @override
  Future<String> status() async => statusValue;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<SelectedHealthConnectors> resolve(
    _FakeBridge bridge, {
    HealthSourcePreference preference = HealthSourcePreference.automatic,
    TargetPlatform platform = TargetPlatform.android,
  }) {
    return HealthConnectorSelector(
      samsung: SamsungHealthConnector(bridge: bridge),
      healthConnect: HealthConnectConnector(),
      platform: platform,
    ).resolve(preference: preference);
  }

  test('Samsung Health instalado sem leitura liberada usa o Health Connect '
      'e diz o motivo', () async {
    final bridge = _FakeBridge(
      installed: true,
      linked: true,
      connects: false,
      statusValue: 'notAuthorized',
    );
    final selected = await resolve(bridge);

    expect(selected.primary.source, HealthAppSource.healthConnect);
    expect(selected.fallback, isNull);
    expect(selected.samsungInstalled, isTrue);
    expect(selected.samsungReady, isFalse);
    expect(selected.samsungStatus, 'notAuthorized');
  });

  test('automático usa o Samsung Health quando ele conecta, com o Health '
      'Connect para FC de repouso e HRV', () async {
    final bridge = _FakeBridge(installed: true, linked: true, connects: true);
    final selected = await resolve(bridge);

    expect(selected.primary.source, HealthAppSource.samsungHealth);
    expect(selected.fallback?.source, HealthAppSource.healthConnect);
    expect(selected.primary.supports(HealthCapability.sleep), isTrue);
    expect(selected.primary.supports(HealthCapability.hrv), isFalse);
    expect(selected.primary.supports(HealthCapability.waterWrite), isFalse);
  });

  test('escolher Health Connect não conecta o Samsung Health', () async {
    final bridge = _FakeBridge(installed: true, linked: true, connects: true);
    final selected = await resolve(
      bridge,
      preference: HealthSourcePreference.healthConnect,
    );

    expect(selected.primary.source, HealthAppSource.healthConnect);
    expect(selected.samsungInstalled, isTrue);
    expect(selected.samsungStatus, isNull);
    expect(bridge.connectCalls, 0);
  });

  test(
    'sem o Samsung Health instalado a escolha vira Health Connect',
    () async {
      final bridge = _FakeBridge(
        installed: false,
        linked: true,
        connects: true,
      );
      final selected = await resolve(
        bridge,
        preference: HealthSourcePreference.samsungHealth,
      );

      expect(selected.primary.source, HealthAppSource.healthConnect);
      expect(selected.samsungInstalled, isFalse);
    },
  );

  test('iPhone ignora a escolha e usa o app Saúde', () async {
    final bridge = _FakeBridge(installed: true, linked: true, connects: true);
    final selected = await resolve(
      bridge,
      preference: HealthSourcePreference.samsungHealth,
      platform: TargetPlatform.iOS,
    );

    expect(selected.primary.source, HealthAppSource.appleHealthKit);
  });

  test('a escolha só aparece no Android', () {
    expect(
      HealthConnectorSelector(
        platform: TargetPlatform.android,
      ).offersSourceChoice,
      isTrue,
    );
    expect(
      HealthConnectorSelector(platform: TargetPlatform.iOS).offersSourceChoice,
      isFalse,
    );
  });

  test('preferência salva desconhecida volta para automático', () {
    expect(
      HealthSourcePreference.fromName('samsungHealth'),
      HealthSourcePreference.samsungHealth,
    );
    expect(
      HealthSourcePreference.fromName('qualquer'),
      HealthSourcePreference.automatic,
    );
    expect(
      HealthSourcePreference.fromName(null),
      HealthSourcePreference.automatic,
    );
  });

  test(
    'facade não diz Samsung Health quando os dados vêm do Health Connect',
    () async {
      final l10n = lookupAppLocalizations(const Locale('pt'));
      final service = FacadeHealthService(
        selector: HealthConnectorSelector(
          samsung: SamsungHealthConnector(
            bridge: _FakeBridge(
              installed: true,
              linked: true,
              connects: false,
              statusValue: 'notAuthorized',
            ),
          ),
          healthConnect: HealthConnectConnector(),
          platform: TargetPlatform.android,
        ),
      );
      // Resolve a fonte sem tocar no plugin de saúde.
      await service.getEnvironmentHistory();

      expect(service.activeSource, HealthAppSource.healthConnect);
      expect(service.sourceName(l10n), l10n.healthSourceHealthConnect);
      expect(service.shouldGuideToHealthConnect, isTrue);
      expect(service.samsungHealthInstalled, isTrue);
      expect(service.samsungStatus, 'notAuthorized');
      expect(service.offersSourceChoice, isTrue);
    },
  );

  test('Samsung Health que não responde cai no Health Connect sem travar',
      () async {
    final bridge = _FakeBridge(installed: true, linked: true, connects: true)
      ..hangs = true;
    final selected = await HealthConnectorSelector(
      samsung: SamsungHealthConnector(bridge: bridge),
      healthConnect: HealthConnectConnector(),
      platform: TargetPlatform.android,
      samsungTimeout: const Duration(milliseconds: 50),
    ).resolve();

    expect(selected.primary.source, HealthAppSource.healthConnect);
    expect(selected.samsungInstalled, isTrue);
  });

  test('antes de resolver, o rótulo é o da plataforma', () {
    final l10n = lookupAppLocalizations(const Locale('pt'));
    final android = FacadeHealthService(
      selector: HealthConnectorSelector(platform: TargetPlatform.android),
    );
    final iphone = FacadeHealthService(
      selector: HealthConnectorSelector(platform: TargetPlatform.iOS),
    );
    expect(android.sourceName(l10n), l10n.healthSourceHealthConnect);
    expect(iphone.sourceName(l10n), l10n.healthSourceApple);
  });
}
