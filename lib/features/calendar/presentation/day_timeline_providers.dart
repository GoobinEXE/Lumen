import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../calm/presentation/calm_providers.dart';
import '../../hyperfocus_expenses/presentation/expense_providers.dart';
import '../../routine_mood/presentation/routine_providers.dart';
import '../../unstuck_assistant/presentation/unstuck_providers.dart';
import '../domain/day_digest.dart';
import '../domain/day_timeline.dart';
import '../domain/device_calendar_event.dart';
import 'day_digest_providers.dart';

/// Compromissos do aparelho de [start] (dia civil) até [days] dias depois.
/// Só lê com o acesso ao calendário já dado.
final deviceEventsProvider =
    FutureProvider.family<List<DeviceCalendarEvent>, (DateTime, int)>((
      ref,
      key,
    ) {
      final (start, days) = key;
      final from = DayDigest.civilDay(start);
      return ref
          .watch(deviceCalendarProvider)
          .eventsBetween(from, from.add(Duration(days: days)));
    });

/// Linha de 24 h do dia: acordar, doses, check-ins, compromissos, Des-Trava
/// e gastos, em ordem de hora.
final dayTimelineProvider =
    FutureProvider.family<List<DayTimelineEvent>, DateTime>((ref, day) async {
      final civil = DayDigest.civilDay(day);
      final digest = await ref.watch(dayDigestProvider(civil).future);
      final events = await ref.watch(deviceEventsProvider((civil, 1)).future);
      final expenses = await ref.watch(expensesProvider.future);
      final sleep = ref.watch(sleepHistoryProvider).valueOrNull ?? const [];
      DateTime? wake;
      for (final night in sleep) {
        if (DayDigest.sameCivilDay(night.wakeTime, civil)) {
          wake = night.wakeTime;
        }
      }
      return buildDayTimeline(
        digest: digest,
        deviceEvents: events,
        wakeTime: wake,
        unstuckSessions: ref.watch(unstuckSessionsProvider),
        calmSessions: ref.watch(calmSessionsProvider),
        expenses: expenses,
      );
    });
