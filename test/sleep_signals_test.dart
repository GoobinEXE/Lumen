import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:noa/core/time/lumen_day.dart';
import 'package:noa/core/time/lumen_day_store.dart';
import 'package:noa/integrations/health/models/in_bed_interval.dart';
import 'package:noa/integrations/sleep_signals/sleep_signal.dart';
import 'package:noa/integrations/sleep_signals/sleep_signal_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Sinais de sono do sistema (docs/DIA_E_SONO.md, 2.7).
void main() {
  SleepSignal event(SleepSignalKind kind, DateTime at) =>
      SleepSignal(source: SleepSignalSource.sleepFocus, kind: kind, start: at);

  group('formato', () {
    test('lê milissegundos da ponte nativa e ISO', () {
      final at = DateTime(2026, 12, 10, 23, 40);
      final native = SleepSignal.fromMap({
        'source': 'sleepFocus',
        'kind': 'asleep',
        'start': at.millisecondsSinceEpoch,
      })!;
      expect(native.start, at);
      final segment = SleepSignal.fromMap({
        'source': 'androidSleepDetection',
        'kind': 'segment',
        'start': at.toIso8601String(),
        'end': at.add(const Duration(hours: 7)).millisecondsSinceEpoch,
      })!;
      expect(segment.end, DateTime(2026, 12, 11, 6, 40));
    });

    test('sinal ilegível volta null', () {
      expect(SleepSignal.fromMap({'source': 'x', 'kind': 'asleep'}), isNull);
      expect(
        SleepSignal.fromMap({
          'source': 'sleepFocus',
          'kind': 'segment',
          'start': 10,
        }),
        isNull,
      );
      expect(SleepSignal.fromMap('texto'), isNull);
    });
  });

  group('noites dos sinais', () {
    test('Foco Sono liga e desliga: uma noite', () {
      final latest = latestSignalSleep([
        event(SleepSignalKind.asleep, DateTime(2026, 12, 10, 23, 40)),
        event(SleepSignalKind.awake, DateTime(2026, 12, 11, 7, 10)),
      ])!;
      expect(latest.onset, DateTime(2026, 12, 10, 23, 40));
      expect(latest.wake, DateTime(2026, 12, 11, 7, 10));
    });

    test('cochilo e "acordou" sem "dormiu" não viram noite', () {
      expect(
        latestSignalSleep([
          event(SleepSignalKind.asleep, DateTime(2026, 12, 11, 14)),
          event(SleepSignalKind.awake, DateTime(2026, 12, 11, 15)),
          event(SleepSignalKind.awake, DateTime(2026, 12, 11, 7)),
        ]),
        isNull,
      );
    });

    test('"dormiu" sem "acordou" por mais de 16 h fica de fora', () {
      expect(
        latestSignalSleep([
          event(SleepSignalKind.asleep, DateTime(2026, 12, 9, 23)),
          event(SleepSignalKind.awake, DateTime(2026, 12, 10, 18)),
        ]),
        isNull,
      );
    });

    test('a noite mais recente vence entre trechos e pares', () {
      final latest = latestSignalSleep([
        SleepSignal(
          source: SleepSignalSource.androidSleepDetection,
          kind: SleepSignalKind.segment,
          start: DateTime(2026, 12, 9, 23),
          end: DateTime(2026, 12, 10, 6, 30),
        ),
        event(SleepSignalKind.asleep, DateTime(2026, 12, 11, 0, 30)),
        event(SleepSignalKind.awake, DateTime(2026, 12, 11, 4, 10)),
      ])!;
      expect(latest.wake, DateTime(2026, 12, 11, 4, 10));
    });
  });

  group('registro e dia do Lumen', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test(
      'não repete o mesmo sinal e descarta o que passou de 14 dias',
      () async {
        final prefs = await SharedPreferences.getInstance();
        final now = DateTime(2026, 12, 11, 9);
        final signal = event(
          SleepSignalKind.asleep,
          DateTime(2026, 12, 10, 23),
        );
        expect(await recordSleepSignals(prefs, [signal], now: now), isTrue);
        expect(await recordSleepSignals(prefs, [signal], now: now), isFalse);
        expect(
          await recordSleepSignals(prefs, [
            event(SleepSignalKind.asleep, DateTime(2026, 11, 20)),
          ], now: now),
          isFalse,
        );
        expect(readSleepSignals(prefs), hasLength(1));
      },
    );

    test(
      'Foco Sono desligado às 04:10 vira o dia antes do corte das 05:00',
      () async {
        final prefs = await SharedPreferences.getInstance();
        await recordSleepSignals(prefs, [
          event(SleepSignalKind.asleep, DateTime(2026, 12, 10, 22)),
          event(SleepSignalKind.awake, DateTime(2026, 12, 11, 4, 10)),
        ], now: DateTime(2026, 12, 11, 4, 20));
        expect(await rememberSleepFromSignals(prefs), isTrue);
        final clock = readLumenDayClock(prefs);
        expect(
          clock.dayOf(DateTime(2026, 12, 11, 4, 30)),
          DateTime(2026, 12, 11),
        );
        expect(clock.dayOf(DateTime(2026, 12, 11, 3)), DateTime(2026, 12, 10));
      },
    );

    test('sono mais antigo que o do app de saúde não substitui', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        lastSleepKey,
        jsonEncode(
          SleepBoundary(
            onset: DateTime(2026, 12, 10, 23),
            wake: DateTime(2026, 12, 11, 7),
          ).toMap(),
        ),
      );
      await recordSleepSignals(prefs, [
        event(SleepSignalKind.asleep, DateTime(2026, 12, 10, 23, 30)),
        event(SleepSignalKind.awake, DateTime(2026, 12, 11, 6, 50)),
      ], now: DateTime(2026, 12, 11, 9));
      expect(await rememberSleepFromSignals(prefs), isFalse);
      expect(readLastSleep(prefs)!.wake, DateTime(2026, 12, 11, 7));
    });
  });

  test('"Na cama" do iPhone: trechos próximos viram uma noite', () {
    final merged = mergeInBedIntervals([
      InBedInterval(
        start: DateTime(2026, 12, 11, 3, 20),
        end: DateTime(2026, 12, 11, 7),
      ),
      InBedInterval(
        start: DateTime(2026, 12, 10, 23),
        end: DateTime(2026, 12, 11, 3),
      ),
      InBedInterval(
        start: DateTime(2026, 12, 11, 14),
        end: DateTime(2026, 12, 11, 14, 30),
      ),
    ]);
    expect(merged, hasLength(2));
    expect(merged.first.start, DateTime(2026, 12, 10, 23));
    expect(merged.first.end, DateTime(2026, 12, 11, 7));
  });
}
