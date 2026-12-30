import 'package:flutter/services.dart';

import 'sleep_signal.dart';

/// O que o aparelho oferece de sinais e ferramentas de sono. Vem da ponte
/// nativa; sem ponte (web, testes), nada é oferecido.
class SleepSignalsStatus {
  const SleepSignalsStatus({
    this.platform = SleepSignalsPlatformKind.none,
    this.sleepDetectionAvailable = false,
    this.sleepDetectionPermission = false,
    this.sleepDetectionEnabled = false,
    this.bedtimeModeSupported = false,
    this.bedtimeModeAccess = false,
    this.bedtimeModeEnabled = false,
  });

  static const none = SleepSignalsStatus();

  final SleepSignalsPlatformKind platform;

  /// Android: Google Play Services com a detecção de sono.
  final bool sleepDetectionAvailable;

  /// Android: permissão "Atividade física" concedida.
  final bool sleepDetectionPermission;

  /// Android: o Lumen pediu os trechos de sono ao Play Services.
  final bool sleepDetectionEnabled;

  /// Android 15 ou mais novo (API de Modos).
  final bool bedtimeModeSupported;

  /// Acesso "Não perturbe" liberado para o Lumen.
  final bool bedtimeModeAccess;

  /// Modo "Hora de dormir" do Lumen criado e agendado.
  final bool bedtimeModeEnabled;

  factory SleepSignalsStatus.fromMap(Map<Object?, Object?> map) {
    bool flag(String key) => map[key] == true;
    return SleepSignalsStatus(
      platform: switch (map['platform']) {
        'ios' => SleepSignalsPlatformKind.ios,
        'android' => SleepSignalsPlatformKind.android,
        _ => SleepSignalsPlatformKind.none,
      },
      sleepDetectionAvailable: flag('sleepDetectionAvailable'),
      sleepDetectionPermission: flag('sleepDetectionPermission'),
      sleepDetectionEnabled: flag('sleepDetectionEnabled'),
      bedtimeModeSupported: flag('bedtimeModeSupported'),
      bedtimeModeAccess: flag('bedtimeModeAccess'),
      bedtimeModeEnabled: flag('bedtimeModeEnabled'),
    );
  }
}

enum SleepSignalsPlatformKind { none, ios, android }

/// O que chegou das ferramentas do sistema com o app fechado: sinais de
/// sono e o pedido de tela de um atalho (`windDown`, `closeDay`).
class SleepSignalInbox {
  const SleepSignalInbox({this.signals = const [], this.route});

  static const empty = SleepSignalInbox();

  final List<SleepSignal> signals;
  final String? route;
}

/// Resultado de ligar o modo "Hora de dormir".
enum BedtimeModeResult { enabled, disabled, needsAccess, needsTimes, failed }

/// Ponte com as ferramentas de sono do sistema (Filtro de Foco e atalhos no
/// iPhone; detecção de sono e modo Hora de dormir no Android). Não lê o app
/// de saúde: o "Na cama" do iPhone vem pelo `HealthService`.
class SleepSignalsPlatform {
  SleepSignalsPlatform({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'dev.prism.lumen/sleep_signals';

  final MethodChannel _channel;

  /// Chamado quando um sinal ou atalho chega com o app aberto.
  void onSignalsChanged(VoidCallback callback) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'signalsChanged') callback();
      return null;
    });
  }

  /// Entrega e esvazia a caixa de entrada da ponte nativa.
  Future<SleepSignalInbox> takeInbox() async {
    try {
      final map = await _channel.invokeMapMethod<Object?, Object?>('takeInbox');
      if (map == null) return SleepSignalInbox.empty;
      final raw = map['signals'];
      final route = map['route'];
      return SleepSignalInbox(
        signals: [
          if (raw is List)
            for (final item in raw) ?SleepSignal.fromMap(item),
        ],
        route: route is String && route.isNotEmpty ? route : null,
      );
    } on PlatformException {
      return SleepSignalInbox.empty;
    } on MissingPluginException {
      return SleepSignalInbox.empty;
    }
  }

  Future<SleepSignalsStatus> status() async {
    try {
      final map = await _channel.invokeMapMethod<Object?, Object?>('status');
      return map == null
          ? SleepSignalsStatus.none
          : SleepSignalsStatus.fromMap(map);
    } on PlatformException {
      return SleepSignalsStatus.none;
    } on MissingPluginException {
      return SleepSignalsStatus.none;
    }
  }

  /// Android: pede a permissão "Atividade física" se faltar e liga a
  /// detecção de sono. Devolve `true` quando ligou.
  Future<bool> setSleepDetection(bool enabled) async {
    try {
      return await _channel.invokeMethod<bool>('setSleepDetection', {
            'enabled': enabled,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Android 15+: cria, atualiza ou tira o modo "Hora de dormir" do Lumen,
  /// que liga na hora de dormir e desliga na hora de acordar (HH:mm).
  Future<BedtimeModeResult> configureBedtimeMode({
    required bool enabled,
    String? sleepTime,
    String? wakeTime,
    required String name,
  }) async {
    try {
      final result = await _channel.invokeMethod<String>(
        'configureBedtimeMode',
        {
          'enabled': enabled,
          'sleepTime': sleepTime,
          'wakeTime': wakeTime,
          'name': name,
        },
      );
      return BedtimeModeResult.values
              .where((r) => r.name == result)
              .firstOrNull ??
          BedtimeModeResult.failed;
    } on PlatformException {
      return BedtimeModeResult.failed;
    } on MissingPluginException {
      return BedtimeModeResult.failed;
    }
  }

  /// Android: abre a lista de apps com acesso "Não perturbe".
  Future<bool> openBedtimeModeAccess() async {
    try {
      return await _channel.invokeMethod<bool>('openPolicyAccess') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
