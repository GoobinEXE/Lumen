import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/localization/locale_provider.dart';
import 'package:noa/core/notifications/reminder_level.dart';
import 'package:noa/core/persistence/async_mutex.dart';
import 'package:noa/core/providers.dart';
import 'package:noa/core/time/lumen_day.dart';
import 'package:noa/features/check_in_reminders/data/check_in_reminder_prefs.dart';
import 'package:noa/features/check_in_reminders/domain/check_in_reminder_settings.dart';
import 'package:noa/features/check_in_reminders/presentation/check_in_reminders_section.dart';
import 'package:noa/features/check_in_reminders/service/check_in_reminder_service.dart';
import 'package:noa/features/routine_mood/domain/mood_entry.dart';
import 'package:noa/features/routine_mood/presentation/check_in_form.dart';
import 'package:noa/features/routine_mood/presentation/day_cards.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Guarda o que o replanejamento recebeu, sem tocar no plugin de aviso.
class _RecordingReminders extends CheckInReminderService {
  _RecordingReminders(super.prefs, {this.onSync});

  final Future<void> Function()? onSync;
  final lastCheckIns = <DateTime?>[];
  final closed = <Set<DateTime>>[];

  @override
  Future<void> sync(
    CheckInReminderSettings settings,
    AppLocalizations l10n, {
    String? wakeTime,
    String? sleepTime,
    LumenDayClock clock = const LumenDayClock(),
    Set<DateTime> closedDays = const {},
    DateTime? lastCheckIn,
  }) {
    lastCheckIns.add(lastCheckIn);
    closed.add(closedDays);
    return onSync?.call() ?? Future<void>.value();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final day = DateTime(2026, 12, 7);
  const on = CheckInReminderSettings(enabled: true);

  test('desligado não planeja nada', () {
    expect(
      checkInReminderTimes(settings: const CheckInReminderSettings(), day: day),
      isEmpty,
    );
  });

  test('almoço e jantar fixos mais dois sorteados, 1 h entre eles', () {
    final times = checkInReminderTimes(settings: on, day: day);
    expect(times, hasLength(4));
    expect(times, contains(DateTime(2026, 12, 7, 12, 30)));
    expect(times, contains(DateTime(2026, 12, 7, 19, 30)));
    for (var i = 1; i < times.length; i++) {
      expect(times[i].difference(times[i - 1]) >= checkInReminderGap, isTrue);
    }
  });

  test('sorteados ficam dentro da janela do ritmo do Perfil', () {
    final settings = on.copyWith(fixedTimes: const [], randomPerDay: 3);
    for (var d = 1; d <= 20; d++) {
      final times = checkInReminderTimes(
        settings: settings,
        day: DateTime(2026, 12, d),
        wakeTime: '07:00',
        sleepTime: '23:00',
      );
      for (final at in times) {
        final minutes = at.hour * 60 + at.minute;
        expect(minutes, greaterThanOrEqualTo(7 * 60 + 30));
        expect(minutes, lessThanOrEqualTo(22 * 60));
      }
    }
  });

  test('o mesmo dia sorteia os mesmos horários', () {
    final a = checkInReminderTimes(settings: on, day: day);
    final b = checkInReminderTimes(settings: on, day: day);
    expect(a, b);
  });

  test('dormir de madrugada fecha a janela às 23:00', () {
    final settings = on.copyWith(fixedTimes: const [], randomPerDay: 3);
    final times = checkInReminderTimes(
      settings: settings,
      day: day,
      wakeTime: '10:00',
      sleepTime: '02:00',
    );
    for (final at in times) {
      expect(at.hour * 60 + at.minute, lessThanOrEqualTo(23 * 60));
      expect(at.hour * 60 + at.minute, greaterThanOrEqualTo(10 * 60 + 30));
    }
  });

  test('JSON volta igual e limita o sorteio', () {
    const settings = CheckInReminderSettings(
      enabled: true,
      fixedTimes: ['08:00', '13:00'],
      randomPerDay: 1,
      level: ReminderLevel.highlighted,
    );
    final restored = CheckInReminderSettings.fromMap(settings.toMap());
    expect(restored.enabled, isTrue);
    expect(restored.fixedTimes, ['08:00', '13:00']);
    expect(restored.randomPerDay, 1);
    expect(restored.level, ReminderLevel.highlighted);
    expect(
      CheckInReminderSettings.fromMap({'randomPerDay': 9}).randomPerDay,
      CheckInReminderSettings.maxRandomPerDay,
    );
  });

  group('replanejar depois de um check-in', () {
    final l10n = lookupAppLocalizations(const Locale('pt'));

    MoodEntry entry(String id, DateTime at, {DateTime? closes}) => MoodEntry(
      id: id,
      timestamp: at,
      valence: 3,
      energy: EnergyLevel.balanced,
      focus: FocusState.focused,
      assignedDay: closes,
      isDayClosing: closes != null,
    );

    Future<SharedPreferences> prefsWith({
      List<MoodEntry> entries = const [],
      CheckInReminderSettings settings = on,
    }) {
      PersistenceLocks.restartForTest();
      SharedPreferences.setMockInitialValues({
        checkInRemindersKey: jsonEncode(settings.toMap()),
        if (entries.isNotEmpty)
          'noa_mood_entries_v2': jsonEncode([
            for (final e in entries) e.toMap(),
          ]),
      });
      return SharedPreferences.getInstance();
    }

    Future<_RecordingReminders> syncWith(List<MoodEntry> entries) async {
      final prefs = await prefsWith(entries: entries);
      final service = _RecordingReminders(prefs);
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
          checkInReminderServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);
      await container.read(checkInReminderSettingsProvider.notifier).sync();
      return service;
    }

    test('sync passa o check-in mais recente, em qualquer ordem', () async {
      final now = DateTime.now();
      final latest = now.subtract(const Duration(minutes: 20));
      final service = await syncWith([
        entry('a', now.subtract(const Duration(hours: 5))),
        entry('b', latest),
        entry('c', now.subtract(const Duration(days: 2))),
      ]);

      expect(service.lastCheckIns, [latest]);
    });

    test(
      'registro no futuro não esconde o último check-in de verdade',
      () async {
        final now = DateTime.now();
        final real = now.subtract(const Duration(minutes: 10));
        final service = await syncWith([
          entry('futuro', now.add(const Duration(hours: 3))),
          entry('real', real),
        ]);

        expect(service.lastCheckIns, [real]);
      },
    );

    test('Fechar ontem feito agora conta pela hora da resposta', () async {
      final now = DateTime.now();
      final yesterday = DateTime(now.year, now.month, now.day - 1);
      final at = now.subtract(const Duration(minutes: 5));
      final service = await syncWith([entry('f', at, closes: yesterday)]);

      expect(service.lastCheckIns, [at]);
      expect(service.closed.single, {yesterday});
    });

    /// Salva um check-in de verdade e devolve depois do fim do Salvar.
    Future<void> save(
      WidgetTester tester,
      SharedPreferences prefs,
      CheckInReminderService service,
    ) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const calendar = MethodChannel('dev.prism.lumen/calendar_bridge');
      messenger.setMockMethodCallHandler(calendar, (_) async => false);
      addTearDown(() => messenger.setMockMethodCallHandler(calendar, null));

      late WidgetRef ref;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
            checkInReminderServiceProvider.overrideWithValue(service),
          ],
          child: Consumer(
            builder: (context, r, _) {
              ref = r;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      var saved = false;
      unawaited(
        saveCheckIn(ref, const CheckInDraft(valence: 4)).then((_) {
          saved = true;
        }),
      );
      for (var i = 0; i < 20 && !saved; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(saved, isTrue, reason: 'a gaveta ficaria aberta');
      // Um pulso a mais para o replanejamento, que corre depois do Salvar.
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets('Salvar check-in replaneja com a hora do registro', (
      tester,
    ) async {
      final prefs = await prefsWith();
      final service = _RecordingReminders(prefs);
      final before = DateTime.now();

      await save(tester, prefs, service);

      final last = service.lastCheckIns.single;
      expect(last, isNotNull);
      expect(last!.isBefore(before), isFalse);
      expect(last.isAfter(DateTime.now()), isFalse);
    });

    testWidgets('aviso que nunca responde não segura a gaveta', (tester) async {
      final prefs = await prefsWith();
      final service = _RecordingReminders(
        prefs,
        onSync: () => Completer<void>().future,
      );

      await save(tester, prefs, service);

      expect(service.lastCheckIns, hasLength(1));
    });

    testWidgets('erro no aviso não derruba o Salvar', (tester) async {
      final prefs = await prefsWith();
      final service = _RecordingReminders(
        prefs,
        onSync: () => Future<void>.error(StateError('sem permissão')),
      );

      await save(tester, prefs, service);

      expect(service.lastCheckIns, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a nota aparece só ligado e ao longo do dia', (tester) async {
      Future<void> pump(CheckInReminderSettings settings) async {
        final prefs = await prefsWith(settings: settings);
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              sharedPreferencesProvider.overrideWithValue(prefs),
              activeLocaleProvider.overrideWithValue(const Locale('pt', 'BR')),
              checkInReminderServiceProvider.overrideWithValue(
                _RecordingReminders(prefs),
              ),
            ],
            child: const MaterialApp(
              locale: Locale('pt', 'BR'),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              home: Scaffold(
                body: SingleChildScrollView(child: CheckInRemindersSection()),
              ),
            ),
          ),
        );
        await tester.pump();
      }

      final note = find.text(l10n.checkInReminderSkipNote);

      await pump(on);
      expect(note, findsOneWidget);

      await pump(on.copyWith(mode: CheckInReminderMode.oncePerDay));
      expect(note, findsNothing);

      await pump(on.copyWith(enabled: false));
      expect(note, findsNothing);
    });
  });
}
