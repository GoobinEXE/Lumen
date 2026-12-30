import 'package:flutter_test/flutter_test.dart';
import 'package:noa/features/profile/domain/care_context.dart';
import 'package:noa/features/profile/domain/daily_rhythm.dart';
import 'package:noa/features/profile/domain/lumen_usage.dart';
import 'package:noa/features/profile/domain/user_profile.dart';

void main() {
  group('UserProfile com acompanhamento e ritmo', () {
    test('perfil salvo antes dos campos novos abre vazio, sem perder nada', () {
      final profile = UserProfile.fromMap({
        'id': 'abc',
        'name': 'Ana',
        'updatedAt': '2026-10-01T10:00:00.000',
        'heightCm': 165.0,
        'voiceToneProfile': 'formal',
      });

      expect(profile.name, 'Ana');
      expect(profile.heightCm, 165.0);
      expect(profile.careContext.isEmpty, isTrue);
      expect(profile.rhythm.isEmpty, isTrue);
    });

    test('ida e volta pelo JSON mantém os campos', () {
      final profile = UserProfile(
        id: 'x',
        updatedAt: DateTime(2026, 11, 12),
        careContext: const CareContext(
          status: CareStatus.inEvaluation,
          presentation: CarePresentation.combined,
          sinceYear: 2024,
          note: '  Esqueço a dose da tarde  ',
        ),
        rhythm: const DailyRhythm(
          wakeTime: '07:00',
          sleepTime: '23:30',
          workDays: [1, 2, 3, 4, 5],
        ),
      );

      final back = UserProfile.fromMap(profile.toMap());
      expect(back.careContext.status, CareStatus.inEvaluation);
      expect(back.careContext.presentation, CarePresentation.combined);
      expect(back.careContext.sinceYear, 2024);
      expect(back.careContext.note, 'Esqueço a dose da tarde');
      expect(back.rhythm.wakeTime, '07:00');
      expect(back.rhythm.sleepTime, '23:30');
      expect(back.rhythm.workDays, [1, 2, 3, 4, 5]);
    });

    test('valor desconhecido ou quebrado vira não informado', () {
      final profile = UserProfile.fromMap({
        'id': 'x',
        'careContext': {
          'status': 'algoNovo',
          'presentation': 42,
          'sinceYear': 1800,
          'note': '   ',
        },
        'rhythm': {
          'wakeTime': '25:00',
          'sleepTime': '7h',
          'workDays': [0, 8, 3, 3, 'seg', 1],
        },
      });

      expect(profile.careContext.isEmpty, isTrue);
      expect(profile.rhythm.wakeTime, isNull);
      expect(profile.rhythm.sleepTime, isNull);
      expect(profile.rhythm.workDays, [1, 3]);
    });
  });

  group('CareContext', () {
    test('ano aceito vai de 1950 até o ano atual', () {
      final now = DateTime(2026, 11, 12);
      expect(CareContext.isValidYear(1950, now: now), isTrue);
      expect(CareContext.isValidYear(2026, now: now), isTrue);
      expect(CareContext.isValidYear(2027, now: now), isFalse);
      expect(CareContext.isValidYear(1949, now: now), isFalse);
    });

    test('limpar campos volta a não informado', () {
      const care = CareContext(status: CareStatus.diagnosed, sinceYear: 2020);
      final cleared = care.copyWith(clearStatus: true, clearSinceYear: true);
      expect(cleared.isEmpty, isTrue);
    });
  });

  group('DailyRhythm', () {
    test('sono planejado cruza a meia-noite', () {
      const rhythm = DailyRhythm(wakeTime: '07:00', sleepTime: '23:30');
      expect(rhythm.plannedSleepMinutes, 450);
    });

    test('sono planejado no mesmo dia e casos sem conta', () {
      expect(
        const DailyRhythm(
          wakeTime: '14:00',
          sleepTime: '06:00',
        ).plannedSleepMinutes,
        480,
      );
      expect(
        const DailyRhythm(
          wakeTime: '07:00',
          sleepTime: '07:00',
        ).plannedSleepMinutes,
        isNull,
      );
      expect(const DailyRhythm(wakeTime: '07:00').plannedSleepMinutes, isNull);
    });

    test('dias ficam em ordem e sem repetição', () {
      final rhythm = DailyRhythm.empty.copyWith(workDays: [5, 1, 5, 3]);
      expect(rhythm.workDays, [1, 3, 5]);
    });
  });

  group('LumenUsage', () {
    test('sem registro não mostra nada', () {
      expect(LumenUsage.fromDays(const []), isNull);
    });

    test('conta dias distintos e acha o primeiro', () {
      final usage = LumenUsage.fromDays([
        DateTime(2026, 11, 3, 22),
        DateTime(2026, 10, 9, 8),
        DateTime(2026, 11, 3, 7),
        DateTime(2026, 11, 10),
      ])!;
      expect(usage.firstDay, DateTime(2026, 10, 9));
      expect(usage.daysWithEntries, 3);
    });
  });
}
