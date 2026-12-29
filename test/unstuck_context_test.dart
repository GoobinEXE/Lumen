import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:noa/core/persistence/async_mutex.dart';
import 'package:noa/features/calendar/domain/day_digest.dart';
import 'package:noa/features/calendar/domain/day_timeline.dart';
import 'package:noa/features/calendar/presentation/day_timeline_view.dart';
import 'package:noa/features/routine_mood/domain/mood_entry.dart';
import 'package:noa/features/unstuck_assistant/data/unstuck_repository.dart';
import 'package:noa/features/unstuck_assistant/data/unstuck_steps_repository.dart';
import 'package:noa/features/unstuck_assistant/domain/unstuck_context.dart';
import 'package:noa/features/unstuck_assistant/domain/unstuck_own_steps.dart';
import 'package:noa/features/unstuck_assistant/domain/unstuck_session.dart';
import 'package:noa/features/unstuck_assistant/presentation/unstuck_copy.dart';
import 'package:noa/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 12, 28, 15);

  MoodEntry entry({
    Duration ago = const Duration(minutes: 30),
    FocusState focus = FocusState.focused,
    EnergyLevel energy = EnergyLevel.balanced,
    bool overload = false,
    DateTime? day,
    bool closing = false,
  }) => MoodEntry(
    id: '$ago$focus$energy$overload$closing',
    timestamp: now.subtract(ago),
    valence: 3,
    energy: energy,
    focus: focus,
    sensoryOverload: overload,
    assignedDay: day,
    isDayClosing: closing,
  );

  group('suggestUnstuckContext', () {
    test('sobrecarga vem antes de tudo', () {
      expect(
        suggestUnstuckContext(
          entry(
            overload: true,
            focus: FocusState.scattered,
            energy: EnergyLevel.drained,
          ),
          now,
        ),
        UnstuckContext.overload,
      );
    });

    test('disperso vem antes de sem energia', () {
      expect(
        suggestUnstuckContext(
          entry(focus: FocusState.scattered, energy: EnergyLevel.drained),
          now,
        ),
        UnstuckContext.scattered,
      );
    });

    test('sem energia vem antes de travado', () {
      expect(
        suggestUnstuckContext(
          entry(focus: FocusState.paralyzed, energy: EnergyLevel.drained),
          now,
        ),
        UnstuckContext.drained,
      );
    });

    test('travado sugere não conseguir começar', () {
      expect(
        suggestUnstuckContext(entry(focus: FocusState.paralyzed), now),
        UnstuckContext.starting,
      );
    });

    test('check-in sem trava e falta de check-in não sugerem nada', () {
      expect(suggestUnstuckContext(entry(), now), isNull);
      expect(
        suggestUnstuckContext(
          entry(focus: FocusState.hyperfocus, energy: EnergyLevel.low),
          now,
        ),
        isNull,
      );
      expect(suggestUnstuckContext(null, now), isNull);
    });

    test('vale até 4 horas e nunca no futuro', () {
      MoodEntry at(Duration ago) =>
          entry(ago: ago, focus: FocusState.scattered);
      expect(
        suggestUnstuckContext(at(const Duration(hours: 4)), now),
        UnstuckContext.scattered,
      );
      expect(
        suggestUnstuckContext(at(const Duration(hours: 4, seconds: 1)), now),
        isNull,
      );
      expect(
        suggestUnstuckContext(at(const Duration(minutes: -1)), now),
        isNull,
      );
    });

    test('fechar ontem não fala do agora; fechar hoje, sim', () {
      final yesterday = entry(
        overload: true,
        closing: true,
        day: DateTime(2026, 12, 27),
      );
      final today = entry(
        overload: true,
        closing: true,
        day: DateTime(2026, 12, 28),
      );
      expect(suggestUnstuckContext(yesterday, now), isNull);
      expect(suggestUnstuckContext(today, now), UnstuckContext.overload);
    });

    test('fechamento de madrugada, antes de dormir, ainda é do dia', () {
      final late = DateTime(2026, 12, 29, 0, 40);
      final closing = MoodEntry(
        id: 'c',
        timestamp: DateTime(2026, 12, 29, 0, 30),
        valence: 2,
        energy: EnergyLevel.drained,
        focus: FocusState.focused,
        assignedDay: DateTime(2026, 12, 28),
        isDayClosing: true,
      );
      expect(
        suggestUnstuckContext(closing, late, today: DateTime(2026, 12, 28)),
        UnstuckContext.drained,
      );
    });
  });

  test('o check-in mais recente ignora futuro e fechamento de ontem', () {
    final morning = entry(
      ago: const Duration(hours: 2),
      focus: FocusState.scattered,
    );
    final older = entry(ago: const Duration(hours: 3), overload: true);
    final closedYesterday = entry(
      ago: const Duration(hours: 1),
      closing: true,
      day: DateTime(2026, 12, 27),
    );
    final future = entry(ago: const Duration(hours: -1), overload: true);
    expect(
      latestCheckInForUnstuck([older, morning, closedYesterday, future], now),
      same(morning),
    );
    expect(latestCheckInForUnstuck(const [], now), isNull);
  });

  group('UnstuckSession', () {
    test('JSON antigo e nome desconhecido leem sem situação', () {
      final old = {'id': 'a', 'startedAt': '2026-11-20T09:00:00.000'};
      expect(UnstuckSession.fromMap(old)!.context, isNull);
      expect(
        UnstuckSession.fromMap({...old, 'context': 'inventado'})!.context,
        isNull,
      );
      expect(UnstuckSession.fromMap({...old, 'context': 3})!.context, isNull);
      expect(
        UnstuckSession(id: 'a', startedAt: now).toMap().containsKey('context'),
        isFalse,
      );
    });

    test('copyWith e o JSON preservam os campos', () {
      final session = UnstuckSession(
        id: 'a',
        startedAt: now,
        assignedDay: DateTime(2026, 12, 27),
        context: UnstuckContext.drained,
      );
      final done = session.copyWith(completed: true);
      expect(done.context, UnstuckContext.drained);
      expect(done.day, DateTime(2026, 12, 27));
      final moved = done.copyWith(context: UnstuckContext.overload);
      expect(moved.completed, isTrue);
      final back = UnstuckSession.fromMap(moved.toMap())!;
      expect(back.context, UnstuckContext.overload);
      expect(back.completed, isTrue);
      expect(back.day, DateTime(2026, 12, 27));
    });
  });

  group('gravação', () {
    setUp(PersistenceLocks.restartForTest);

    Future<SharedPreferences> prefsWith(Map<String, Object> values) {
      SharedPreferences.setMockInitialValues(values);
      return SharedPreferences.getInstance();
    }

    test('setContext troca só a situação da abertura', () async {
      final repo = UnstuckRepository(await prefsWith({}));
      final first = await repo.start(now, day: DateTime(2026, 12, 28));
      final second = await repo.start(now, context: UnstuckContext.scattered);
      await repo.markCompleted(first.id);
      await repo.setContext(first.id, UnstuckContext.overload);
      final saved = {for (final s in repo.readSync()) s.id: s};
      expect(saved[first.id]!.context, UnstuckContext.overload);
      expect(saved[first.id]!.completed, isTrue);
      expect(saved[second.id]!.context, UnstuckContext.scattered);
      expect(saved[second.id]!.completed, isFalse);
    });

    test('passos da pessoa voltam iguais e vazio usa o do Lumen', () async {
      final prefs = await prefsWith({});
      final repo = UnstuckStepsRepository(prefs);
      expect(repo.readSync(), isEmpty);
      await repo.save({
        UnstuckContext.starting: UnstuckOwnSteps(first: '  Pôr o tênis \n '),
        UnstuckContext.overload: UnstuckOwnSteps(first: ' ', second: '\n'),
      });
      expect(repo.readSync(), {
        UnstuckContext.starting: UnstuckOwnSteps(first: 'Pôr o tênis'),
      });

      // Gravar uma situação não mexe nas outras.
      await repo.save({
        UnstuckContext.drained: UnstuckOwnSteps(second: 'Uma linha'),
      });
      expect(repo.readSync().keys, {
        UnstuckContext.starting,
        UnstuckContext.drained,
      });

      await repo.save({UnstuckContext.starting: UnstuckOwnSteps()});
      expect(repo.readSync().keys, {UnstuckContext.drained});
    });

    test('gravações ao mesmo tempo não se atropelam', () async {
      final repo = UnstuckStepsRepository(await prefsWith({}));
      await Future.wait([
        for (final context in UnstuckContext.values)
          repo.save({context: UnstuckOwnSteps(first: context.name)}),
      ]);
      expect(repo.readSync(), hasLength(UnstuckContext.values.length));
    });

    test('texto ilegível lê vazio e não se perde', () async {
      final prefs = await prefsWith({unstuckStepsKey: '{quebrado'});
      final repo = UnstuckStepsRepository(prefs);
      expect(repo.readSync(), isEmpty);

      await repo.save({UnstuckContext.starting: UnstuckOwnSteps()});
      expect(prefs.getString(unstuckStepsKey), '{quebrado');

      await repo.save({UnstuckContext.starting: UnstuckOwnSteps(first: 'A')});
      expect(repo.readSync()[UnstuckContext.starting]!.first, 'A');
      expect(prefs.getString(unstuckStepsUnreadableKey), '{quebrado');
    });

    test('campo de outro tipo não derruba a leitura', () async {
      final prefs = await prefsWith({
        unstuckStepsKey: jsonEncode({
          'starting': 'texto solto',
          'scattered': {'first': 7, 'second': 'Guardar o celular'},
          'futuro': {'first': 'de outra versão'},
        }),
      });
      final repo = UnstuckStepsRepository(prefs);
      expect(repo.readSync(), {
        UnstuckContext.scattered: UnstuckOwnSteps(second: 'Guardar o celular'),
      });
      await repo.save({UnstuckContext.drained: UnstuckOwnSteps(first: 'B')});
      expect(
        (jsonDecode(prefs.getString(unstuckStepsKey)!) as Map).keys,
        contains('futuro'),
      );
    });
  });

  group('textos', () {
    final l10n = lookupAppLocalizations(const Locale('pt'));

    test('passo da pessoa entra no lugar, com o botão Feito', () {
      final steps = unstuckStepsFor(
        l10n,
        UnstuckContext.drained,
        UnstuckOwnSteps(second: 'Só a primeira linha'),
      );
      expect(steps, hasLength(3));
      expect(steps[0].title, l10n.unstuckDrainedStep1Title);
      expect(steps[1], (
        title: l10n.unstuckCustomStepTitle(2),
        instruction: 'Só a primeira linha',
        action: l10n.unstuckStep1Action,
      ));
      expect(steps[2].title, l10n.unstuckDrainedStep3Title);
    });

    test('título de tarefa é a primeira frase e compara sem caixa', () {
      expect(unstuckStepAsTask('Beba água. Só isso.'), 'Beba água');
      expect(unstuckStepAsTask('Abrir site.com.br'), 'Abrir site.com.br');
      expect(unstuckStepAsTask('画面から目を離す。10回呼吸する。'), '画面から目を離す');
      expect(unstuckStepAsTask('水を飲む。'), '水を飲む');
      expect(sameUnstuckTask('  beba   ÁGUA ', 'Beba água.'), isTrue);
      expect(sameUnstuckTask('Beba água', 'Beba chá'), isFalse);
    });

    test('linha do dia mostra a situação quando existe', () async {
      await initializeDateFormatting('pt');
      final day = DateTime(2026, 12, 28);
      final events = buildDayTimeline(
        digest: DayDigest(
          day: day,
          checkIns: const [],
          snapshots: const [],
          medicationLogs: const [],
          completedTaskTitles: const [],
        ),
        unstuckSessions: [
          UnstuckSession(id: 'a', startedAt: DateTime(2026, 12, 28, 9)),
          UnstuckSession(
            id: 'b',
            startedAt: DateTime(2026, 12, 28, 10),
            completed: true,
            context: UnstuckContext.scattered,
          ),
        ],
      );
      expect(events[0].detail, isNull);
      expect(events[1].detail, 'scattered');
      expect(timelineText(l10n, events[0]), l10n.timelineUnstuckOpened);
      expect(
        timelineText(l10n, events[1]),
        '${l10n.timelineUnstuckDone} · ${l10n.unstuckContextScattered}',
      );
    });
  });
}
