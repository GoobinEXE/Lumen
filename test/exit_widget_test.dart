import 'dart:convert';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/notifications/reminder_notification_bus.dart';
import 'package:noa/core/persistence/async_mutex.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/core/time/lumen_day.dart';
import 'package:noa/features/exit_checklist/data/exit_widget_repository.dart';
import 'package:noa/features/exit_checklist/domain/exit_checklist.dart';
import 'package:noa/features/exit_checklist/domain/exit_widget.dart';
import 'package:noa/features/exit_checklist/presentation/exit_checklist_card.dart';
import 'package:noa/features/exit_checklist/presentation/exit_widget_providers.dart';
import 'package:noa/integrations/system/exit_widget_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

ExitWidgetTap tap(int seq, ExitItem? item, bool checked, DateTime at) =>
    ExitWidgetTap(seq: seq, item: item, checked: checked, at: at);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Toques do widget', () {
    const clock = LumenDayClock(cutoffMinutes: 300);
    final day = DateTime(2026, 12, 28);
    final nine = DateTime(2026, 12, 28, 9);
    final empty = ExitChecklistState(day: day);

    test('entram na ordem do aparelho, mesmo fora de ordem na lista', () {
      final next = applyExitWidgetTaps(empty, [
        tap(2, ExitItem.keys, false, nine.add(const Duration(seconds: 5))),
        tap(1, ExitItem.keys, true, nine),
        tap(3, ExitItem.wallet, true, nine.add(const Duration(seconds: 6))),
      ], dayOf: clock.dayOf);
      expect(next.checked, {ExitItem.wallet});
    });

    test('repetir a mesma lista não muda nada', () {
      final taps = [tap(1, ExitItem.keys, true, nine)];
      final once = applyExitWidgetTaps(empty, taps, dayOf: clock.dayOf);
      final twice = applyExitWidgetTaps(once, taps, dayOf: clock.dayOf);
      expect(once.checked, {ExitItem.keys});
      expect(identical(once, twice), isTrue);
    });

    test('mudança feita depois no app vale mais, por item', () {
      final later = nine.add(const Duration(minutes: 5));
      final app = empty
          .mark(ExitItem.keys, checked: true, at: nine)
          .mark(ExitItem.keys, checked: false, at: later);
      final next = applyExitWidgetTaps(app, [
        tap(1, ExitItem.keys, true, nine.add(const Duration(minutes: 1))),
        tap(2, ExitItem.phone, true, nine.add(const Duration(minutes: 1))),
      ], dayOf: clock.dayOf);
      expect(next.checked, {ExitItem.phone});
    });

    test('limpar no app também vale mais que toque anterior', () {
      final cleared = empty.clear(at: nine.add(const Duration(minutes: 5)));
      final next = applyExitWidgetTaps(cleared, [
        tap(1, ExitItem.keys, true, nine),
      ], dayOf: clock.dayOf);
      expect(next.checked, isEmpty);
    });

    test('o dia vira no corte, não à meia-noite', () {
      final next = applyExitWidgetTaps(empty, [
        tap(1, ExitItem.keys, true, DateTime(2026, 12, 28, 4, 30)),
        tap(2, ExitItem.wallet, true, DateTime(2026, 12, 29, 1)),
        tap(3, ExitItem.phone, true, DateTime(2026, 12, 29, 5, 30)),
      ], dayOf: clock.dayOf);
      expect(next.checked, {ExitItem.wallet});
    });

    test('item desconhecido e toque ilegível ficam de fora', () {
      final unknown = ExitWidgetTap.fromMap({
        'seq': 1,
        'item': 'umbrella',
        'checked': true,
        'at': nine.millisecondsSinceEpoch,
      });
      expect(unknown?.item, isNull);
      expect(ExitWidgetTap.fromMap({'seq': 'x'}), isNull);
      expect(
        identical(
          applyExitWidgetTaps(empty, [unknown!], dayOf: clock.dayOf),
          empty,
        ),
        isTrue,
      );
    });

    test('a hora de cada item vai e volta no JSON, e o antigo ainda lê', () {
      final saved = empty.mark(ExitItem.keys, checked: true, at: nine);
      final back = ExitChecklistState.fromMap(
        jsonDecode(jsonEncode(saved.toMap())) as Map<String, dynamic>,
      );
      expect(back?.changedAt, {ExitItem.keys: nine});

      final old = ExitChecklistState.fromMap({
        'day': '2026-12-28',
        'checked': ['keys'],
      });
      expect(old?.checked, {ExitItem.keys});
      expect(old?.changedAt, isEmpty);
    });

    test('relógio que volta não faz a hora andar para trás', () {
      final next = empty
          .mark(ExitItem.keys, checked: true, at: nine)
          .mark(
            ExitItem.keys,
            checked: false,
            at: nine.subtract(const Duration(hours: 1)),
          );
      expect(next.changedAt[ExitItem.keys]!.isAfter(nine), isTrue);
    });
  });

  group('Itens do widget', () {
    test('começa com todos, na ordem do app', () {
      expect(ExitWidgetConfig().visible, ExitItem.values);
    });

    test('esconde e move; o último item não sai', () {
      var config = ExitWidgetConfig().move(5, 0);
      expect(config.order.first, ExitItem.glasses);
      for (final item in ExitItem.values) {
        config = config.setVisible(item, false);
      }
      expect(config.visible, [ExitItem.glasses]);
      expect(config.canHide(ExitItem.glasses), isFalse);
    });

    test('grava, lê, completa item novo e tolera JSON ilegível', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final repo = ExitWidgetRepository(prefs);
      await repo.save(
        ExitWidgetConfig().move(2, 0).setVisible(ExitItem.wallet, false),
      );
      expect(repo.read().visible, [
        ExitItem.phone,
        ExitItem.keys,
        ExitItem.headphones,
        ExitItem.medication,
        ExitItem.glasses,
      ]);

      await prefs.setString(
        exitWidgetKey,
        '{"order":["wallet","umbrella"],"hidden":["umbrella"]}',
      );
      expect(repo.read().order.first, ExitItem.wallet);
      expect(repo.read().visible, hasLength(ExitItem.values.length));

      await prefs.setString(exitWidgetKey, '{quebrado');
      expect(repo.read().visible, ExitItem.values);
    });
  });

  test('o retrato leva a janela do dia, a ordem e os textos', () {
    final wake = DateTime(2026, 12, 28, 4, 10);
    final snapshot = ExitWidgetSnapshot.of(
      state: ExitChecklistState(
        day: DateTime(2026, 12, 28),
        checked: const {ExitItem.keys, ExitItem.wallet},
      ),
      config: ExitWidgetConfig().setVisible(ExitItem.wallet, false),
      clock: LumenDayClock(
        cutoffMinutes: 300,
        lastSleep: SleepBoundary(
          onset: wake.subtract(const Duration(hours: 6)),
          wake: wake,
        ),
      ),
      labelOf: (item) => item.name,
      title: 'titulo',
      countOf: (checked, total) => '$checked/$total',
      checkedLabel: 'sim',
      uncheckedLabel: 'não',
    );
    final json = jsonDecode(snapshot.toJson()) as Map<String, dynamic>;
    expect(json['dayStart'], wake.millisecondsSinceEpoch);
    expect(json['resetAt'], DateTime(2026, 12, 29, 5).millisecondsSinceEpoch);
    expect((json['items'] as List), hasLength(5));
    // Item escondido não entra na contagem.
    expect(snapshot.checkedCount, 1);
    expect(json['counts'], ['0/5', '1/5', '2/5', '3/5', '4/5', '5/5']);
  });

  group('Sincronia com o widget', () {
    const channel = MethodChannel(ExitWidgetBridge.channelName);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late List<Map<Object?, Object?>> pending;
    late List<MethodCall> updates;
    late List<String?> savedAtUpdate;
    late bool openDay;
    late bool nativeAccepts;
    late SharedPreferences prefs;

    setUp(() async {
      PersistenceLocks.restartForTest();
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      pending = [];
      updates = [];
      savedAtUpdate = [];
      openDay = false;
      nativeAccepts = true;
      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'readInbox':
            return {'taps': pending, 'openDay': openDay};
          case 'update':
            updates.add(call);
            savedAtUpdate.add(prefs.getString('noa_exit_checklist_v1'));
            if (!nativeAccepts) throw PlatformException(code: 'x');
            final ack = (call.arguments as Map)['ack'] as int;
            pending = [
              for (final item in pending)
                if ((item['seq']! as int) > ack) item,
            ];
            return true;
        }
        return null;
      });
    });

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    ProviderContainer open() {
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    Map<Object?, Object?> raw(int seq, String item, bool checked) => {
      'seq': seq,
      'item': item,
      'checked': checked,
      'at': DateTime.now().millisecondsSinceEpoch,
    };

    test('aplica, grava antes de confirmar e abre o Dia', () async {
      pending = [raw(7, 'keys', true), raw(8, 'wallet', true)];
      openDay = true;
      var opened = false;
      void listener() => opened = true;
      ReminderNotificationBus.openCheckIn.addListener(listener);
      addTearDown(
        () => ReminderNotificationBus.openCheckIn.removeListener(listener),
      );
      final container = open();
      await container.read(exitWidgetSyncProvider).sync();
      await pumpEventQueue();

      expect(container.read(exitChecklistProvider).checked, {
        ExitItem.keys,
        ExitItem.wallet,
      });
      final acked = updates.indexWhere(
        (call) => (call.arguments as Map)['ack'] == 8,
      );
      expect(acked, isNot(-1));
      expect(savedAtUpdate[acked], contains('wallet'));
      expect(pending, isEmpty);
      expect(opened, isTrue);
    });

    test('sem confirmação o toque volta na abertura seguinte', () async {
      pending = [raw(1, 'keys', true)];
      nativeAccepts = false;
      await open().read(exitWidgetSyncProvider).sync();
      expect(pending, hasLength(1));

      nativeAccepts = true;
      final again = open();
      await again.read(exitWidgetSyncProvider).sync();
      expect(again.read(exitChecklistProvider).checked, {ExitItem.keys});
      expect(pending, isEmpty);
    });

    test('marcar no app e mudar os itens atualizam o widget', () async {
      final container = open();
      await container.read(exitWidgetSyncProvider).sync();
      updates.clear();

      await container
          .read(exitChecklistProvider.notifier)
          .toggle(ExitItem.phone);
      await pumpEventQueue();
      expect(updates, hasLength(1));
      final items =
          (jsonDecode((updates.single.arguments as Map)['snapshot'] as String)
                  as Map)['items']
              as List;
      expect(items[2]['checked'], isTrue);

      await container
          .read(exitWidgetConfigProvider.notifier)
          .setVisible(ExitItem.glasses, false);
      await pumpEventQueue();
      expect(updates, hasLength(2));
    });
  });
}
