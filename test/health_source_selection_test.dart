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
  String statusValue;
  int connectCalls = 0;
  final List<Duration> timeouts = [];
  final List<bool> forced = [];

  /// Resultado por tentativa; depois da lista vale [connects]. Cada item
  /// também troca o [statusValue] (ex.: `timeout` e depois `ready`).
  List<(bool, String)> script = const [];

  @override
  Future<bool> isAvailable() async => installed;

  @override
  Future<bool> isSdkLinked() async => linked;

  /// Quando definido, o connect nunca responde (Samsung Health travado).
  bool hangs = false;

  @override
  Future<bool> connect({
    Duration timeout = const Duration(seconds: 4),
    bool force = false,
  }) async {
    connectCalls++;
    timeouts.add(timeout);
    forced.add(force);
    if (hangs) return Completer<bool>().future;
    if (connectCalls <= script.length) {
      final (ok, status) = script[connectCalls - 1];
      statusValue = status;
      return ok;
    }
    return connects;
  }

  @override
  Future<Map<String, Object?>> diagnostics() async => {
    'manufacturer': 'Xiaomi',
    'status': statusValue,
  };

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
      delay: (_) async {},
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

  test('Samsung Health escolhido sem o pacote visível tenta o SDK mesmo '
      'assim (instalado por fora da loja em celular de outra marca)', () async {
    final bridge = _FakeBridge(installed: false, linked: true, connects: true);
    final selected = await resolve(
      bridge,
      preference: HealthSourcePreference.samsungHealth,
    );

    expect(selected.primary.source, HealthAppSource.samsungHealth);
    expect(selected.fallback?.source, HealthAppSource.healthConnect);
    expect(selected.samsungReady, isTrue);
    expect(bridge.forced, [true]);
  });

  test('automático sem o pacote visível não tenta o Samsung Health', () async {
    final bridge = _FakeBridge(installed: false, linked: true, connects: true);
    final selected = await resolve(bridge);

    expect(selected.primary.source, HealthAppSource.healthConnect);
    expect(bridge.connectCalls, 0);
  });

  test('automático tenta uma vez, curta e sem forçar', () async {
    final bridge = _FakeBridge(
      installed: true,
      linked: true,
      connects: false,
      statusValue: 'timeout',
    );
    final selected = await resolve(bridge);

    expect(selected.primary.source, HealthAppSource.healthConnect);
    expect(bridge.connectCalls, 1);
    expect(bridge.timeouts, [const Duration(seconds: 4)]);
    expect(bridge.forced, [false]);
    expect(selected.samsungStatus, 'timeout');
  });

  test('Samsung Health escolhido que demora a acordar conecta na 2ª '
      'tentativa, com mais tempo', () async {
    final bridge = _FakeBridge(installed: true, linked: true, connects: false)
      ..script = [(false, 'timeout'), (true, 'ready')];
    final selected = await resolve(
      bridge,
      preference: HealthSourcePreference.samsungHealth,
    );

    expect(selected.primary.source, HealthAppSource.samsungHealth);
    expect(selected.samsungAttempts, 2);
    expect(bridge.timeouts, [
      const Duration(seconds: 6),
      const Duration(seconds: 10),
    ]);
  });

  test('Samsung Health escolhido que nunca responde esgota as três '
      'tentativas e cai no Health Connect com o motivo', () async {
    final bridge = _FakeBridge(
      installed: true,
      linked: true,
      connects: false,
      statusValue: 'timeout',
    );
    final selected = await resolve(
      bridge,
      preference: HealthSourcePreference.samsungHealth,
    );

    expect(selected.primary.source, HealthAppSource.healthConnect);
    expect(selected.samsungAttempts, 3);
    expect(selected.samsungStatus, 'timeout');
    expect(bridge.timeouts.last, const Duration(seconds: 15));
  });

  test('erro que pede ação da pessoa não repete a tentativa', () async {
    final bridge = _FakeBridge(
      installed: true,
      linked: true,
      connects: false,
      statusValue: 'notAuthorized',
    );
    final selected = await resolve(
      bridge,
      preference: HealthSourcePreference.samsungHealth,
    );

    expect(bridge.connectCalls, 1);
    expect(selected.samsungStatus, 'notAuthorized');
  });

  test(
    'Samsung Health escolhido e ausente de verdade diz que não achou',
    () async {
      final bridge = _FakeBridge(
        installed: false,
        linked: true,
        connects: false,
        statusValue: 'notInstalled',
      );
      final selected = await resolve(
        bridge,
        preference: HealthSourcePreference.samsungHealth,
      );

      expect(selected.primary.source, HealthAppSource.healthConnect);
      expect(selected.samsungStatus, 'notInstalled');
      expect(bridge.connectCalls, 1);
    },
  );

  test(
    'Android sem resposta nem do canal conta como timeout e tenta de novo',
    () async {
      final bridge = _FakeBridge(installed: true, linked: true, connects: true)
        ..hangs = true;
      final selected = await HealthConnectorSelector(
        samsung: SamsungHealthConnector(bridge: bridge),
        healthConnect: HealthConnectConnector(),
        platform: TargetPlatform.android,
        samsungTimeout: const Duration(milliseconds: 20),
        delay: (_) async {},
      ).resolve(preference: HealthSourcePreference.samsungHealth);

      expect(selected.primary.source, HealthAppSource.healthConnect);
      expect(selected.samsungStatus, 'timeout');
      expect(bridge.connectCalls, 3);
    },
  );

  test('facade com o Samsung Health escolhido tenta de novo depois de um '
      'minuto e passa a ler por ele', () async {
    var now = DateTime(2026, 11, 13, 9);
    final bridge = _FakeBridge(installed: true, linked: true, connects: false)
      ..script = [(false, 'notAuthorized'), (true, 'ready')];
    final service = FacadeHealthService(
      selector: HealthConnectorSelector(
        samsung: SamsungHealthConnector(bridge: bridge),
        healthConnect: HealthConnectConnector(),
        platform: TargetPlatform.android,
        delay: (_) async {},
      ),
      preference: HealthSourcePreference.samsungHealth,
      clock: () => now,
    );

    await service.getEnvironmentHistory();
    expect(service.activeSource, HealthAppSource.healthConnect);
    expect(service.samsungStatus, 'notAuthorized');

    now = now.add(const Duration(seconds: 30));
    await service.getEnvironmentHistory();
    expect(bridge.connectCalls, 1, reason: 'antes de um minuto não insiste');

    now = now.add(const Duration(seconds: 31));
    await service.getEnvironmentHistory();
    expect(service.activeSource, HealthAppSource.samsungHealth);
    expect(service.samsungStatus, 'ready');
  });

  test('Tentar de novo resolve na hora, sem esperar o minuto', () async {
    final bridge = _FakeBridge(installed: true, linked: true, connects: false)
      ..script = [(false, 'notInitialized'), (true, 'ready')];
    final service = FacadeHealthService(
      selector: HealthConnectorSelector(
        samsung: SamsungHealthConnector(bridge: bridge),
        healthConnect: HealthConnectConnector(),
        platform: TargetPlatform.android,
        delay: (_) async {},
      ),
      preference: HealthSourcePreference.samsungHealth,
    );

    await service.getEnvironmentHistory();
    expect(service.activeSource, HealthAppSource.healthConnect);

    await service.retrySource();
    expect(service.activeSource, HealthAppSource.samsungHealth);
    expect((await service.sourceDiagnostics())['manufacturer'], 'Xiaomi');
  });

  test('leituras em paralelo esperam a mesma tentativa', () async {
    final bridge = _FakeBridge(installed: true, linked: true, connects: true);
    final service = FacadeHealthService(
      selector: HealthConnectorSelector(
        samsung: SamsungHealthConnector(bridge: bridge),
        healthConnect: HealthConnectConnector(),
        platform: TargetPlatform.android,
      ),
      preference: HealthSourcePreference.samsungHealth,
    );

    await Future.wait([
      service.getEnvironmentHistory(),
      service.getEnvironmentHistory(),
      service.getStateOfMindHistory(),
    ]);
    expect(bridge.connectCalls, 1);
  });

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

  test(
    'Samsung Health que não responde cai no Health Connect sem travar',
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
    },
  );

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
