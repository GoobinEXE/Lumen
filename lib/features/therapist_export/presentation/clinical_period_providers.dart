import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../integrations/health/models/daily_recovery_snapshot.dart';
import '../../../integrations/health/models/sleep_record.dart';
import '../../medications/domain/medication_log.dart';
import '../../medications/presentation/providers/medication_providers.dart';
import '../../routine_mood/domain/mood_entry.dart';
import '../../routine_mood/domain/routine_export.dart';
import '../../routine_mood/domain/routine_snapshot.dart';
import '../../routine_mood/presentation/routine_providers.dart';
import '../domain/export_adherence.dart';
import '../domain/export_period.dart';
import '../domain/period_export_stats.dart';

const clinicalPeriodChoices = [7, 14, 30];

/// Período da Pasta clínica. A tela de detalhe usa o mesmo, para o bloco e o
/// detalhe mostrarem sempre os mesmos números.
final clinicalPeriodDaysProvider = StateProvider.autoDispose<int>(
  (ref) => clinicalPeriodChoices.first,
);

/// Padrão seguro: pauta e fechamento ocultos até a pessoa mudar o controle.
final hideIntimateNotesProvider = StateProvider.autoDispose<bool>(
  (ref) => true,
);

/// Registros de um período, já recortados: base do card, do WhatsApp, do PDF
/// da Pasta clínica e das telas de detalhe.
class ClinicalPeriodData {
  const ClinicalPeriodData({
    required this.now,
    required this.periodDays,
    required this.sleep,
    required this.checkIns,
    required this.recovery,
    required this.routineSnapshots,
    required this.doseLogs,
    required this.doseAdherence,
  });

  /// Momento do recorte: todas as listas usam o mesmo.
  final DateTime now;
  final int periodDays;
  final List<SleepRecord> sleep;

  /// Com a nota livre. O que sai do aparelho usa [exportCheckIns].
  final List<MoodEntry> checkIns;
  final List<DailyRecoverySnapshot> recovery;
  final List<RoutineSnapshot> routineSnapshots;
  final List<MedicationLog> doseLogs;
  final List<DoseAdherence> doseAdherence;

  List<MoodEntry> get exportCheckIns =>
      checkIns.map(moodEntryForExport).toList();

  List<RoutineExportLine> routineLines({required bool hideIntimateNotes}) =>
      routineExportLines(
        snapshots: routineSnapshots,
        now: now,
        periodDays: periodDays,
        hideIntimateNotes: hideIntimateNotes,
      );

  PeriodExportStats get stats => PeriodExportStats.from(
    sleepRecords: sleep,
    moodEntries: checkIns,
    recoverySnapshots: recovery,
    routineLines: routineLines(hideIntimateNotes: true),
  );
}

final clinicalPeriodDataProvider = Provider.autoDispose
    .family<ClinicalPeriodData, int>((ref, periodDays) {
      final now = DateTime.now();
      // Enquanto a leitura de 30 dias não chega, vale o histórico do Início.
      final sleep =
          ref.watch(exportSleepHistoryProvider(periodDays)).valueOrNull ??
          ref.watch(sleepHistoryProvider).valueOrNull ??
          const <SleepRecord>[];
      final recovery =
          ref.watch(exportRecoveryHistoryProvider(periodDays)).valueOrNull ??
          ref.watch(recoveryHistoryProvider).valueOrNull ??
          const <DailyRecoverySnapshot>[];
      final checkIns =
          ref.watch(moodEntriesProvider).valueOrNull ?? const <MoodEntry>[];
      final logs =
          ref.watch(medicationLogsHistoryProvider).valueOrNull ??
          const <MedicationLog>[];

      List<T> inPeriod<T>(List<T> items, DateTime Function(T item) dateOf) =>
          datedInPeriod(items, dateOf, now: now, periodDays: periodDays);

      return ClinicalPeriodData(
        now: now,
        periodDays: periodDays,
        sleep: inPeriod(sleep, (record) => record.date),
        checkIns: inPeriod(checkIns, (entry) => entry.timestamp),
        recovery: inPeriod(recovery, (record) => record.date),
        routineSnapshots: inPeriod(
          ref.watch(recentRoutineSnapshotsProvider).valueOrNull ??
              const <RoutineSnapshot>[],
          (snapshot) => snapshot.savedAt,
        ),
        doseLogs: doseLogsInPeriod(
          logs: logs,
          now: now,
          periodDays: periodDays,
        ),
        doseAdherence: doseAdherenceForPeriod(
          logs: logs,
          now: now,
          periodDays: periodDays,
        ),
      );
    });
