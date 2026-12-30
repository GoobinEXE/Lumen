import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers.dart';
import '../../../../integrations/health/models/heart_rate_sample.dart';
import '../../../calendar/domain/day_digest.dart';
import '../../../calendar/presentation/day_digest_providers.dart';
import '../../../health_sync/data/health_sync_prefs.dart';
import 'medication_providers.dart';

/// FC depois de cada dose tomada no dia (J3), da tomada até o fim da duração
/// cadastrada (ou agora). Só lê com a sincronização ligada; sem amostra, o
/// remédio fica de fora do mapa.
class DoseHeartRate {
  const DoseHeartRate({required this.summary, required this.restingBpm});

  final HeartRateSummary summary;
  final double? restingBpm;

  bool get isPeak => summary.isPeakOver(restingBpm);
}

final doseHeartRateProvider =
    FutureProvider.family<Map<String, DoseHeartRate>, DateTime>((
      ref,
      day,
    ) async {
      if (!ref.watch(healthSyncEnabledProvider)) return const {};
      final civil = DayDigest.civilDay(day);
      final digest = await ref.watch(dayDigestProvider(civil).future);
      final taken = [
        for (final log in digest.medicationLogs)
          if (log.takenAt != null) log,
      ];
      if (taken.isEmpty) return const {};
      final meds = await ref.watch(medicationsListProvider.future);
      final hoursById = {for (final m in meds) m.id: m.effectDurationHours};
      final recovery =
          ref.watch(recoveryHistoryProvider).valueOrNull ?? const [];
      double? resting;
      for (final r in recovery) {
        if (DayDigest.sameCivilDay(r.date, civil)) resting = r.restingHeartRate;
      }
      final now = DateTime.now();
      final health = ref.watch(healthServiceProvider);
      final result = <String, DoseHeartRate>{};
      for (final log in taken) {
        final start = log.takenAt!;
        var end = start.add(Duration(hours: hoursById[log.medicationId] ?? 4));
        if (end.isAfter(now)) end = now;
        if (!end.isAfter(start)) continue;
        final samples = await health.getHeartRateSamples(
          start: start,
          end: end,
        );
        final summary = HeartRateSummary.of(samples, start, end);
        if (summary == null) continue;
        result[log.id] = DoseHeartRate(summary: summary, restingBpm: resting);
      }
      return result;
    });
