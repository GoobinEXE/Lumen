import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/calendar/domain/day_digest.dart';
import 'package:noa/features/calendar/domain/day_timeline.dart';
import 'package:noa/features/calm/data/calm_repository.dart';
import 'package:noa/features/calm/domain/calm_session.dart';
import 'package:noa/features/calm/domain/calm_settings.dart';
import 'package:noa/features/calm/domain/calm_technique.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('contagem pelo relógio', () {
    CalmMoment at(CalmTechnique technique, double seconds, {int minutes = 1}) {
      final phases = technique.breathPhases;
      return calmMomentAt(
        phases,
        Duration(milliseconds: (seconds * 1000).round()),
        calmSessionLength(phases, minutes),
      );
    }

    test('expiração longa: 4 s para inspirar, 6 para soltar', () {
      expect(at(CalmTechnique.longExhale, 0).phase.kind, CalmPhaseKind.inhale);
      expect(at(CalmTechnique.longExhale, 0).phaseSecondsLeft, 4);
      expect(at(CalmTechnique.longExhale, 0).level, 0);
      expect(at(CalmTechnique.longExhale, 3.9).phaseSecondsLeft, 1);
      final out = at(CalmTechnique.longExhale, 4);
      expect(out.phase.kind, CalmPhaseKind.exhale);
      expect(out.phaseSecondsLeft, 6);
      expect(out.level, 1);
      expect(at(CalmTechnique.longExhale, 10).phase.kind, CalmPhaseKind.inhale);
    });

    test('suspiro duplo solta por mais tempo do que inspira', () {
      expect(
        [
          for (final s in [0.0, 3.0, 5.0, 11.0])
            at(CalmTechnique.cyclicSigh, s).phase.kind,
        ],
        [
          CalmPhaseKind.inhale,
          CalmPhaseKind.topUp,
          CalmPhaseKind.exhale,
          CalmPhaseKind.inhale,
        ],
      );
      final phases = CalmTechnique.cyclicSigh.breathPhases;
      expect(
        phases[2].seconds,
        greaterThan(phases[0].seconds + phases[1].seconds),
      );
    });

    test('quadrada: quatro fases de 4 s, círculo parado nas pausas', () {
      expect(at(CalmTechnique.box, 5).phase.kind, CalmPhaseKind.hold);
      expect(at(CalmTechnique.box, 5).level, 1);
      expect(at(CalmTechnique.box, 13).phase.kind, CalmPhaseKind.rest);
      expect(at(CalmTechnique.box, 13).level, 0);
    });

    test('a sessão fecha o último ciclo e termina soltando o ar', () {
      for (final technique in CalmTechnique.values.where(
        (t) => t.isBreathing,
      )) {
        final phases = technique.breathPhases;
        final cycle = phases.fold(0, (sum, p) => sum + p.seconds);
        for (final minutes in calmMinuteOptions) {
          final total = calmSessionLength(phases, minutes).inSeconds;
          expect(total % cycle, 0);
          expect(total, inInclusiveRange(minutes * 60, minutes * 60 + cycle));
        }
        expect(phases.last.to, 0);
        // As fases se encaixam: o círculo não pula.
        for (var i = 0; i < phases.length; i++) {
          expect(phases[i].from, phases[(i - 1) % phases.length].to);
        }
      }
    });

    test('tempo passado do fim e relógio atrasado não quebram', () {
      final late = at(CalmTechnique.longExhale, 4000);
      expect((late.done, late.secondsLeft, late.level), (true, 0, 0));
      final early = at(CalmTechnique.longExhale, -30);
      expect((early.done, early.phaseIndex), (false, 0));
    });

    test('o índice da fase só cresce', () {
      var last = -1;
      for (var s = 0.0; s < 60; s += 0.5) {
        final index = at(CalmTechnique.box, s).phaseIndex;
        expect(index, greaterThanOrEqualTo(last));
        last = index;
      }
    });

    test('uma volta de músculo: 5 s de tensão e 10 de descanso', () {
      final seconds = musclePhases.fold(0, (sum, p) => sum + p.seconds);
      expect(muscleRound.inSeconds, seconds);
    });
  });

  group('sessões e escolhas', () {
    Future<CalmRepository> repo([Map<String, Object> stored = const {}]) async {
      SharedPreferences.setMockInitialValues(stored);
      return CalmRepository(await SharedPreferences.getInstance());
    }

    test('guarda o dia do Lumen, o fim e a resposta', () async {
      final r = await repo();
      final id = await r.start(
        DateTime(2026, 12, 28, 0, 40),
        day: DateTime(2026, 12, 27),
        technique: CalmTechnique.box,
      );
      await r.markCompleted(id);
      await r.setAnswer(id, CalmAnswer.same);
      final saved = r.readSync().single;
      expect(saved.day, DateTime(2026, 12, 27));
      expect(saved.technique, CalmTechnique.box);
      expect((saved.completed, saved.answer), (true, CalmAnswer.same));
    });

    test('para em 400 e tira a mais antiga', () async {
      final r = await repo({
        calmSessionsKey: jsonEncode([
          for (var i = 0; i < CalmRepository.cap; i++)
            CalmSession(
              id: '$i',
              startedAt: DateTime(2026),
              technique: CalmTechnique.muscles,
            ).toMap(),
        ]),
      });
      await r.start(
        DateTime(2026, 2),
        day: DateTime(2026, 2),
        technique: CalmTechnique.box,
      );
      final all = r.readSync();
      expect((all.length, all.first.id), (CalmRepository.cap, '1'));
    });

    test('texto ilegível não é trocado por lista vazia', () async {
      final r = await repo({calmSessionsKey: '{quebrado'});
      await r.start(
        DateTime(2026),
        day: DateTime(2026),
        technique: CalmTechnique.box,
      );
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(calmSessionsKey), '{quebrado');
    });

    test(
      'escolhas voltam como foram salvas; valor estranho lê o padrão',
      () async {
        final r = await repo();
        await r.saveSettings(
          const CalmSettings(
            first: CalmTechnique.grounding,
            minutes: 5,
            haptics: false,
            record: false,
          ),
        );
        final read = r.readSettings();
        expect(
          (read.first, read.minutes, read.haptics, read.record),
          (CalmTechnique.grounding, 5, false, false),
        );
        final odd = CalmSettings.fromMap({'first': 'x', 'minutes': 40});
        expect((odd.first, odd.minutes), (CalmTechnique.longExhale, 3));
        final broken = await repo({calmSettingsKey: '['});
        expect(broken.readSettings().minutes, 3);
      },
    );
  });

  test('a linha do dia usa o dia do Lumen da sessão', () {
    final session = CalmSession(
      id: 'a',
      startedAt: DateTime(2026, 12, 28, 1),
      assignedDay: DateTime(2026, 12, 27),
      technique: CalmTechnique.longExhale,
      answer: CalmAnswer.better,
    );
    List<DayTimelineEvent> on(DateTime day) => buildDayTimeline(
      digest: DayDigest(
        day: day,
        checkIns: const [],
        snapshots: const [],
        medicationLogs: const [],
        completedTaskTitles: const [],
      ),
      calmSessions: [session],
    );
    expect(on(DateTime(2026, 12, 28)), isEmpty);
    final event = on(DateTime(2026, 12, 27)).single;
    expect(event.eventType, TimelineEventType.calmSession);
    expect((event.title, event.detail), ('longExhale', 'better'));
  });

  test('o Acalmar agora fica fora do export clínico', () {
    final files = Directory(
      'lib/features/therapist_export',
    ).listSync(recursive: true).whereType<File>();
    for (final file in files) {
      expect(file.readAsStringSync(), isNot(contains('features/calm')));
      expect(file.readAsStringSync(), isNot(contains('/calm/')));
    }
  });

  test('o nome antigo saiu dos textos nos quatro idiomas', () {
    final old = RegExp(
      r'des-?trava\b|destravar|destrabar|unstuck|modo resgate|rescue mode|'
      'modo rescate|アンスタック|レスキュー',
      caseSensitive: false,
    );
    for (final locale in ['pt', 'en', 'es', 'ja']) {
      final arb =
          jsonDecode(File('lib/l10n/app_$locale.arb').readAsStringSync())
              as Map<String, dynamic>;
      for (final MapEntry(:key, :value) in arb.entries) {
        if (key.startsWith('@') || value is! String) continue;
        expect(old.hasMatch(value), isFalse, reason: '$locale $key: $value');
      }
    }
  });
}
