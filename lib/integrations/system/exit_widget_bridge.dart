import 'package:flutter/services.dart';

import '../../features/exit_checklist/domain/exit_widget.dart';

enum ExitWidgetPlatform { none, ios, android }

/// O que o aparelho oferece para o widget da tela de início.
class ExitWidgetStatus {
  const ExitWidgetStatus({
    this.platform = ExitWidgetPlatform.none,
    this.canPin = false,
  });

  final ExitWidgetPlatform platform;

  /// Android: a tela de início aceita o pedido de adicionar pelo app.
  final bool canPin;

  bool get isSupported => platform != ExitWidgetPlatform.none;
}

/// O que o widget guardou com o app fechado.
class ExitWidgetInbox {
  const ExitWidgetInbox({this.taps = const [], this.openDay = false});

  final List<ExitWidgetTap> taps;

  /// A pessoa tocou fora dos itens: o app abre no Dia.
  final bool openDay;
}

/// Ponte com o widget "Cadê minhas coisas?" (WidgetKit no iPhone, AppWidget
/// no Android). O widget lê uma cópia pronta do estado e guarda os toques
/// numa fila própria. A fila só anda com o `ack` de [update], então um toque
/// não se perde se o app fechar no meio.
class ExitWidgetBridge {
  ExitWidgetBridge({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'dev.prism.lumen/widgets';

  final MethodChannel _channel;

  /// Chamado quando chega um toque ou pedido de tela com o app aberto.
  void onChanged(void Function() callback) {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'exitWidgetChanged') callback();
      return null;
    });
  }

  Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<ExitWidgetStatus> status() async {
    final map = await _invoke<Map<Object?, Object?>>('status');
    if (map == null) return const ExitWidgetStatus();
    return ExitWidgetStatus(
      platform: switch (map['platform']) {
        'ios' => ExitWidgetPlatform.ios,
        'android' => ExitWidgetPlatform.android,
        _ => ExitWidgetPlatform.none,
      },
      canPin: map['canPin'] == true,
    );
  }

  /// Toques ainda não confirmados. Ler não apaga; o pedido de tela sai.
  Future<ExitWidgetInbox> readInbox() async {
    final map = await _invoke<Map<Object?, Object?>>('readInbox');
    if (map == null) return const ExitWidgetInbox();
    final raw = map['taps'];
    return ExitWidgetInbox(
      taps: [
        if (raw is List)
          for (final item in raw) ?ExitWidgetTap.fromMap(item),
      ],
      openDay: map['openDay'] == true,
    );
  }

  /// Entrega o estado novo, redesenha o widget e confirma os toques até
  /// [ack]. Devolve `false` quando o lado nativo não recebeu.
  Future<bool> update({required String snapshot, required int ack}) async =>
      await _invoke<bool>('update', {'snapshot': snapshot, 'ack': ack}) ??
      false;

  /// Android: abre a janela da tela de início para adicionar o widget.
  Future<bool> requestPin() async => await _invoke<bool>('requestPin') ?? false;
}
