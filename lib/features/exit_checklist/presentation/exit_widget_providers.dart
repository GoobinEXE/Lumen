import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_provider.dart';
import '../../../core/notifications/reminder_notification_bus.dart';
import '../../../core/persistence/async_mutex.dart';
import '../../../core/providers.dart';
import '../../../core/time/lumen_day_store.dart';
import '../../../integrations/system/exit_widget_bridge.dart';
import '../data/exit_widget_repository.dart';
import '../domain/exit_checklist.dart';
import '../domain/exit_widget.dart';
import 'exit_checklist_card.dart';

final exitWidgetBridgeProvider = Provider<ExitWidgetBridge>(
  (ref) => ExitWidgetBridge(),
);

/// Se o aparelho tem widget na tela de início e se o app pode adicioná-lo.
final exitWidgetStatusProvider = FutureProvider<ExitWidgetStatus>(
  (ref) => ref.watch(exitWidgetBridgeProvider).status(),
);

class ExitWidgetConfigNotifier extends StateNotifier<ExitWidgetConfig> {
  ExitWidgetConfigNotifier(this._repo) : super(_repo.read());

  final ExitWidgetRepository _repo;

  Future<void> setVisible(ExitItem item, bool visible) =>
      _set(state.setVisible(item, visible));

  Future<void> move(int from, int to) => _set(state.move(from, to));

  Future<void> _set(ExitWidgetConfig next) async {
    if (identical(next, state)) return;
    state = next;
    await _repo.save(next);
  }
}

final exitWidgetConfigProvider =
    StateNotifierProvider<ExitWidgetConfigNotifier, ExitWidgetConfig>(
      (ref) => ExitWidgetConfigNotifier(
        ExitWidgetRepository(ref.watch(sharedPreferencesProvider)),
      ),
    );

/// O que o widget mostra agora: marcações do dia do Lumen, itens escolhidos e
/// textos no idioma ativo.
final exitWidgetSnapshotProvider = Provider<ExitWidgetSnapshot>((ref) {
  final l10n = ref.watch(appLocalizationsProvider);
  return ExitWidgetSnapshot.of(
    state: ref
        .watch(exitChecklistProvider)
        .forDay(ref.watch(lumenTodayProvider)),
    config: ref.watch(exitWidgetConfigProvider),
    clock: ref.watch(lumenDayClockProvider),
    labelOf: (item) => exitItemLabel(l10n, item),
    title: l10n.exitChecklistTitle,
    countOf: (checked, total) => checked == total
        ? l10n.exitChecklistAllSet
        : l10n.exitChecklistCount(checked, total),
    checkedLabel: l10n.exitWidgetItemChecked,
    uncheckedLabel: l10n.exitWidgetItemUnchecked,
  );
});

/// Mantém o widget e o checklist iguais. O checklist gravado pelo app é a
/// fonte; o widget só acrescenta toques, que entram por [sync].
class ExitWidgetSync {
  ExitWidgetSync(this._ref);

  final Ref _ref;
  final AsyncMutex _queue = AsyncMutex();
  int _ack = 0;
  (String, int)? _sent;

  ExitWidgetBridge get _bridge => _ref.read(exitWidgetBridgeProvider);

  /// Traz os toques do widget, grava no checklist, confirma e redesenha.
  /// Roda na abertura, na volta ao app e quando a ponte avisa.
  Future<void> sync() => _queue.synchronized(() async {
    final inbox = await _bridge.readInbox();
    if (inbox.taps.isNotEmpty) {
      final clock = _ref.read(lumenDayClockProvider);
      final today = clock.dayOf(DateTime.now());
      if (_ref.read(lumenTodayProvider) != today) {
        _ref.invalidate(lumenTodayProvider);
      }
      await _ref
          .read(exitChecklistProvider.notifier)
          .applyWidgetTaps(inbox.taps, today: today, dayOf: clock.dayOf);
      // Só depois de gravado: se o app fechar antes, os toques voltam.
      _ack = inbox.taps.fold(_ack, (ack, tap) => math.max(ack, tap.seq));
    }
    await _send();
    if (inbox.openDay) ReminderNotificationBus.requestOpenCheckIn();
  });

  /// O estado do app mudou: o widget acompanha na hora.
  Future<void> push() => _queue.synchronized(_send);

  Future<void> _send() async {
    final snapshot = _ref.read(exitWidgetSnapshotProvider).toJson();
    if (_sent == (snapshot, _ack)) return;
    if (await _bridge.update(snapshot: snapshot, ack: _ack)) {
      _sent = (snapshot, _ack);
    }
  }
}

final exitWidgetSyncProvider = Provider<ExitWidgetSync>((ref) {
  final sync = ExitWidgetSync(ref);
  ref.watch(exitWidgetBridgeProvider).onChanged(sync.sync);
  ref.listen(exitWidgetSnapshotProvider, (_, _) => sync.push());
  return sync;
});
