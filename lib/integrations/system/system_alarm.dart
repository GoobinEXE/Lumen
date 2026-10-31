import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Estado da permissão de alarmes do sistema (AlarmKit, iOS 26+).
enum SystemAlarmStatus { unsupported, notDetermined, denied, authorized }

/// Um alarme do sistema. Use [hour]/[minute]/[weekdays] para repetir toda
/// semana ou [at] para tocar uma vez.
class SystemAlarmSpec {
  const SystemAlarmSpec({
    required this.ref,
    required this.title,
    required this.stopLabel,
    required this.payload,
    this.snoozeLabel,
    this.snoozeMinutes = 15,
    this.hour,
    this.minute,
    this.weekdays = const [],
    this.at,
  });

  /// Agrupa o alarme e seus adiamentos (ex.: `medId|08:00`, `taskId`).
  final String ref;
  final String title;
  final String stopLabel;
  final String? snoozeLabel;
  final int snoozeMinutes;

  /// Mesmo JSON da notificação local; volta no toque do botão.
  final String payload;
  final int? hour;
  final int? minute;

  /// 1 = segunda … 7 = domingo.
  final List<int> weekdays;
  final DateTime? at;

  Map<String, Object?> toMap() => {
        'ref': ref,
        'title': title,
        'stopLabel': stopLabel,
        if (snoozeLabel != null) 'snoozeLabel': snoozeLabel,
        'snoozeMinutes': snoozeMinutes,
        'payload': payload,
        if (hour != null) 'hour': hour,
        if (minute != null) 'minute': minute,
        if (weekdays.isNotEmpty) 'weekdays': weekdays,
        if (at != null) 'atMs': at!.millisecondsSinceEpoch,
      };
}

enum SystemAlarmAction { stop, snooze }

/// Toque num botão do alarme, guardado pelo iOS até o Dart rodar.
class SystemAlarmTap {
  const SystemAlarmTap({
    required this.action,
    required this.payload,
    required this.at,
  });

  final SystemAlarmAction action;
  final String payload;
  final DateTime at;
}

/// Ponte para o alarme do iPhone. Fora do iOS 26+ tudo vira no-op.
/// Os serviços de lembrete chamam esta API; a UI não abre o canal.
class SystemAlarm {
  SystemAlarm({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(_channelName);

  static const String _channelName = 'dev.prism.lumen/system_alarm';

  final MethodChannel _channel;

  bool get _platformHasAlarms =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  Future<SystemAlarmStatus> status() => _status('status');

  Future<SystemAlarmStatus> requestAuthorization() =>
      _status('requestAuthorization');

  /// Troca todos os alarmes de [group]. Adiamentos feitos no botão ficam
  /// enquanto o `ref` estiver em [activeRefs]. Devolve quantos agendou.
  Future<int> replace({
    required String group,
    required List<SystemAlarmSpec> alarms,
    Set<String> activeRefs = const {},
  }) async {
    if (!_platformHasAlarms) return 0;
    try {
      final count = await _channel.invokeMethod<int>('replace', {
        'group': group,
        'alarms': [for (final alarm in alarms) alarm.toMap()],
        'activeRefs': activeRefs.toList(),
      });
      return count ?? 0;
    } on PlatformException catch (e) {
      debugPrint('[SystemAlarm] replace: $e');
      return 0;
    } on MissingPluginException {
      return 0;
    }
  }

  Future<void> cancelSnoozes({required String group, required String ref}) async {
    if (!_platformHasAlarms) return;
    try {
      await _channel.invokeMethod<void>('cancelRef', {'group': group, 'ref': ref});
    } on PlatformException catch (e) {
      debugPrint('[SystemAlarm] cancelRef: $e');
    } on MissingPluginException {
      return;
    }
  }

  /// Toques em Tomei/Concluir/Adiar desde a última leitura.
  Future<List<SystemAlarmTap>> drainTaps() async {
    if (!_platformHasAlarms) return const [];
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('drainPending');
      final taps = <SystemAlarmTap>[];
      for (final item in raw ?? const []) {
        if (item is! Map) continue;
        final payload = item['payload'];
        final at = item['at'];
        if (payload is! String || at is! int) continue;
        taps.add(
          SystemAlarmTap(
            action: item['action'] == 'snooze'
                ? SystemAlarmAction.snooze
                : SystemAlarmAction.stop,
            payload: payload,
            at: DateTime.fromMillisecondsSinceEpoch(at),
          ),
        );
      }
      return taps;
    } on PlatformException catch (e) {
      debugPrint('[SystemAlarm] drain: $e');
      return const [];
    } on MissingPluginException {
      return const [];
    }
  }

  Future<SystemAlarmStatus> _status(String method) async {
    if (!_platformHasAlarms) return SystemAlarmStatus.unsupported;
    try {
      final raw = await _channel.invokeMethod<String>(method);
      return SystemAlarmStatus.values.firstWhere(
        (value) => value.name == raw,
        orElse: () => SystemAlarmStatus.unsupported,
      );
    } on PlatformException {
      return SystemAlarmStatus.unsupported;
    } on MissingPluginException {
      return SystemAlarmStatus.unsupported;
    }
  }
}
