import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../core/persistence/async_mutex.dart';
import '../../../core/persistence/stored_json.dart';
import '../../../core/time/civil_day.dart';
import '../../../core/time/lumen_day.dart';
import '../domain/dose_event_merge.dart';
import '../domain/medication.dart';
import '../domain/medication_log.dart';

class MedicationRepository {
  static const String _medsKey = 'noa_medications_list_v2';
  static const String _logsKey = 'noa_medication_logs_v2';
  final SharedPreferences _prefs;

  /// Blob inteiro ilegível: não sobrescrever. Itens podres só são pulados.
  var _preserveUnreadableMeds = false;
  var _preserveUnreadableLogs = false;

  /// Cache deste isolate. A gravação recarrega o disco antes: o handler da
  /// notificação escreve noutro isolate e não enxerga este cache.
  static List<Medication>? _medsCache;
  static List<MedicationLog>? _logsCache;
  static String? _medsRawFingerprint;
  static String? _logsRawFingerprint;

  MedicationRepository(this._prefs);

  Future<T> _synchronized<T>(Future<T> Function() action) {
    return PersistenceLocks.medications.synchronized(() async {
      // A ação da notificação grava noutro isolate. Sem reload, o cache
      // deste processo relê o log antigo e a próxima gravação apaga a dose.
      await _prefs.reload();
      _medsCache = null;
      _logsCache = null;
      _medsRawFingerprint = null;
      _logsRawFingerprint = null;
      return action();
    });
  }

  bool _hasStatus(MedicationLog log) =>
      log.isTaken ||
      log.skipped ||
      log.snoozedUntil != null ||
      log.acknowledgedAt != null;

  Future<List<Medication>> getMedications() async => _readMeds();

  Future<void> saveMedication(Medication med) {
    return _synchronized(() async {
      final list = List<Medication>.from(await _readMeds());
      final index = list.indexWhere((m) => m.id == med.id);
      if (index >= 0) {
        list[index] = med;
      } else {
        list.add(med);
      }
      await _saveMedications(list);
    });
  }

  Future<void> deleteMedication(String id) {
    return _synchronized(() async {
      final list = await _readMeds();
      await _saveMedications(list.where((m) => m.id != id).toList());
    });
  }

  Future<List<MedicationLog>> getAllLogs() =>
      Future<List<MedicationLog>>.value(_readLogs());

  Future<List<MedicationLog>> getLogsForDate(DateTime date) {
    return _synchronized(() => _getLogsForDate(date));
  }

  /// Doses do dia [day] da pessoa. A agenda de remédio é de relógio, então
  /// o dia vai do corte de [clock] ao corte do dia seguinte: a dose das 00:30
  /// é da noite de [day], e a do dia civil antes do corte é da noite
  /// anterior. Reconcilia e grava os dois dias civis.
  Future<List<MedicationLog>> getLogsForPersonDay(
    DateTime day,
    LumenDayClock clock,
  ) {
    return _synchronized(() async {
      final civil = civilDay(day);
      final next = DateTime(civil.year, civil.month, civil.day + 1);
      await _moveSettledAcrossMidnight(civil, clock);
      final own = await _getLogsForDate(civil, clock);
      final night = await _getLogsForDate(next, clock);
      return _personDayLogs(own, night, clock);
    });
  }

  /// O horário do remédio mudou para o outro lado da meia-noite (23:30 para
  /// 00:15) depois de a dose da noite ser tomada ou pulada: o registro vai
  /// junto, para a mesma dose não voltar como pendente.
  Future<void> _moveSettledAcrossMidnight(
    DateTime day,
    LumenDayClock clock,
  ) async {
    final meds = await _readMeds();
    final logs = List<MedicationLog>.from(_readLogs());
    if (_preserveUnreadableLogs || _preserveUnreadableMeds) return;
    var changed = false;
    for (final med in meds) {
      if (!med.active || med.scheduledTimes.length != 1) continue;
      var slot = _timeOnDay(day, med.scheduledTimes.single);
      if (clock.isNightClock(slot.hour * 60 + slot.minute)) {
        slot = DateTime(
          day.year,
          day.month,
          day.day + 1,
          slot.hour,
          slot.minute,
        );
      }
      if (!med.daysOfWeek.contains(slot.weekday)) continue;
      final settled = logs
          .where(
            (log) =>
                log.medicationId == med.id &&
                log.isSettled &&
                clock.scheduleDayOf(log.scheduledTime) == day,
          )
          .toList();
      if (settled.any((log) => _sameMinute(log.scheduledTime, slot))) continue;
      final moved = settled
          .where(
            (log) =>
                log.source == MedicationLogSource.lumen &&
                !isSameCivilDay(log.scheduledTime, slot),
          )
          .lastOrNull;
      if (moved == null) continue;
      logs.removeWhere(
        (log) =>
            log.medicationId == med.id && _sameMinute(log.scheduledTime, slot),
      );
      logs[logs.indexWhere((log) => log.id == moved.id)] = moved.copyWith(
        scheduledTime: slot,
      );
      changed = true;
    }
    if (changed) await _saveLogs(logs);
  }

  /// [getLogsForPersonDay] sem reconciliar nem gravar (digest / feed).
  Future<List<MedicationLog>> getLogsForPersonDayReadOnly(
    DateTime day,
    LumenDayClock clock,
  ) async {
    final civil = civilDay(day);
    final next = DateTime(civil.year, civil.month, civil.day + 1);
    return _personDayLogs(
      await getLogsForDateReadOnly(civil),
      await getLogsForDateReadOnly(next),
      clock,
    );
  }

  static List<MedicationLog> _personDayLogs(
    List<MedicationLog> own,
    List<MedicationLog> nextDay,
    LumenDayClock clock,
  ) {
    int minutes(MedicationLog log) =>
        log.scheduledTime.hour * 60 + log.scheduledTime.minute;
    return [
      for (final log in own)
        if (!clock.isNightClock(minutes(log))) log,
      for (final log in nextDay)
        if (clock.isNightClock(minutes(log))) log,
    ]..sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));
  }

  /// Leitura do dia sem reconciliar nem gravar (digest / feed).
  Future<List<MedicationLog>> getLogsForDateReadOnly(DateTime date) async {
    final day = civilDay(date);
    return _readLogs()
        .where((log) => isSameCivilDay(log.scheduledTime, day))
        .toList()
      ..sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));
  }

  Future<List<MedicationLog>> _getLogsForDate(
    DateTime date, [
    LumenDayClock clock = const LumenDayClock(),
  ]) async {
    final allLogs = _readLogs();
    final meds = await _readMeds();
    if (_preserveUnreadableLogs || _preserveUnreadableMeds) {
      final day = civilDay(date);
      return allLogs
          .where((log) => isSameCivilDay(log.scheduledTime, day))
          .toList();
    }
    final day = civilDay(date);
    final medsById = {for (final med in meds) med.id: med};

    final otherDays = <MedicationLog>[];
    final dayLogs = <MedicationLog>[];
    for (final log in allLogs) {
      if (isSameCivilDay(log.scheduledTime, day)) {
        if (medsById.containsKey(log.medicationId)) {
          dayLogs.add(log);
        }
      } else {
        otherDays.add(log);
      }
    }

    final reconciled = alignDayLogs(day, meds, dayLogs, clock);
    final changed =
        reconciled.length != dayLogs.length ||
        !_sameLogList(reconciled, dayLogs);
    final droppedOrphans = allLogs.length != otherDays.length + dayLogs.length;
    if (changed || droppedOrphans) {
      await _saveLogs([...otherDays, ...reconciled]);
    }
    reconciled.sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));
    return reconciled;
  }

  /// Reconcilição pura do dia — testável sem SharedPreferences.
  ///
  /// Dose já resolvida só acompanha a mudança de horário dentro da mesma noite
  /// ou do mesmo dia da pessoa ([clock]): a das 00:15, de ontem à noite, não
  /// vira a das 23:30 de hoje.
  static List<MedicationLog> alignDayLogs(
    DateTime day,
    List<Medication> meds,
    List<MedicationLog> dayLogs, [
    LumenDayClock clock = const LumenDayClock(),
  ]) {
    bool sameNight(MedicationLog log, DateTime slot) =>
        !log.isSettled ||
        clock.scheduleDayOf(log.scheduledTime) == clock.scheduleDayOf(slot);

    final result = <MedicationLog>[];
    final used = <String>{};

    for (final med in meds.where((m) => m.active)) {
      if (!med.daysOfWeek.contains(day.weekday)) continue;
      final display = '${med.name} ${med.dosage}';
      final wanted = <DateTime>[];
      final wantedKeys = <String>{};
      for (final timeStr in med.scheduledTimes) {
        final scheduled = _timeOnDay(day, timeStr);
        final key = _minuteKey(scheduled);
        if (!wantedKeys.add(key)) continue;
        wanted.add(scheduled);
      }
      wanted.sort();

      final own = dayLogs.where((l) => l.medicationId == med.id).toList();
      final matched = <MedicationLog>[];
      final loose = <MedicationLog>[];
      for (final log in own) {
        final key = _minuteKey(log.scheduledTime);
        if (wantedKeys.contains(key)) {
          matched.add(
            log.medicationName == display
                ? log
                : log.copyWith(medicationName: display),
          );
        } else {
          loose.add(log);
        }
      }

      final matchedKeys = {
        for (final log in matched) _minuteKey(log.scheduledTime),
      };
      final openSlots = wanted
          .where((slot) => !matchedKeys.contains(_minuteKey(slot)))
          .toList();
      final movable =
          loose.where((log) => log.source == MedicationLogSource.lumen).toList()
            ..sort((a, b) => a.scheduledTime.compareTo(b.scheduledTime));

      final relocated = <MedicationLog>[];
      final leftover = <MedicationLog>[];
      for (final log in movable) {
        final index = openSlots.indexWhere((slot) => sameNight(log, slot));
        if (index < 0) {
          leftover.add(log);
          continue;
        }
        relocated.add(
          log.copyWith(
            medicationName: display,
            scheduledTime: openSlots.removeAt(index),
          ),
        );
      }

      final coveredById = <String, MedicationLog>{
        for (final log in matched) log.id: log,
        for (final log in relocated) log.id: log,
      };
      final coveredKeys = {
        for (final log in coveredById.values) _minuteKey(log.scheduledTime),
      };
      for (final slot in wanted) {
        final key = _minuteKey(slot);
        if (coveredKeys.contains(key)) continue;
        final created = MedicationLog(
          id: const Uuid().v4(),
          medicationId: med.id,
          medicationName: display,
          scheduledTime: slot,
        );
        coveredById[created.id] = created;
        coveredKeys.add(key);
      }

      result.addAll(coveredById.values);
      used.addAll(own.map((log) => log.id));

      final resultIds = coveredById.keys.toSet();
      for (final log in leftover) {
        if (_staticHasStatus(log)) {
          result.add(
            log.medicationName == display
                ? log
                : log.copyWith(medicationName: display),
          );
          resultIds.add(log.id);
        }
      }
      for (final log in loose) {
        if (log.source == MedicationLogSource.appleHealth &&
            !resultIds.contains(log.id)) {
          result.add(log);
          resultIds.add(log.id);
        }
      }
    }

    final medIds = {for (final med in meds) med.id};
    for (final log in dayLogs) {
      if (used.contains(log.id)) continue;
      if (!medIds.contains(log.medicationId)) continue;
      if (_staticHasStatus(log)) result.add(log);
    }

    return result;
  }

  static bool _staticHasStatus(MedicationLog log) =>
      log.isTaken || log.skipped || log.snoozedUntil != null;

  static String _minuteKey(DateTime t) =>
      '${t.year}-${t.month}-${t.day} ${t.hour}:${t.minute}';

  bool _sameLogList(List<MedicationLog> a, List<MedicationLog> b) {
    if (a.length != b.length) return false;
    final byId = {for (final log in b) log.id: log};
    for (final log in a) {
      final other = byId[log.id];
      if (other == null) return false;
      if (other.medicationName != log.medicationName) return false;
      if (!_sameMinute(other.scheduledTime, log.scheduledTime)) return false;
      if (other.takenAt != log.takenAt) return false;
      if (other.skipped != log.skipped) return false;
    }
    return true;
  }

  static DateTime _timeOnDay(DateTime day, String timeStr) {
    final parts = timeStr.split(':');
    final hour = int.tryParse(parts[0]) ?? 8;
    final min = int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0;
    return DateTime(day.year, day.month, day.day, hour, min);
  }

  Future<void> reload() async {
    await _prefs.reload();
    _medsCache = null;
    _logsCache = null;
    _medsRawFingerprint = null;
    _logsRawFingerprint = null;
  }

  Future<MedicationLog> ensureDoseLog({
    required String medicationId,
    required String medicationName,
    required DateTime scheduled,
  }) {
    return _synchronized(() async {
      final allLogs = List<MedicationLog>.from(_readLogs());
      for (final log in allLogs) {
        if (log.medicationId == medicationId &&
            _sameMinute(log.scheduledTime, scheduled)) {
          return log;
        }
      }

      final sameDay = allLogs
          .where(
            (log) =>
                log.medicationId == medicationId &&
                log.source == MedicationLogSource.lumen &&
                isSameCivilDay(log.scheduledTime, scheduled),
          )
          .toList();
      final statusful = sameDay.where(_hasStatus).toList();
      if (statusful.length == 1) return statusful.first;
      if (sameDay.length == 1) return sameDay.first;

      final created = MedicationLog(
        id: const Uuid().v4(),
        medicationId: medicationId,
        medicationName: medicationName,
        scheduledTime: scheduled,
      );
      allLogs.add(created);
      await _saveLogs(allLogs);
      return created;
    });
  }

  Future<MedicationLog?> logById(String id) async {
    for (final log in _readLogs()) {
      if (log.id == id) return log;
    }
    return null;
  }

  Future<void> markAsTaken(String logId, DateTime takenAt) {
    return _synchronized(() async {
      final allLogs = List<MedicationLog>.from(_readLogs());
      final index = allLogs.indexWhere((l) => l.id == logId);
      if (index < 0) return;
      final log = allLogs[index];
      if (log.isTaken) return;
      allLogs[index] = log.copyWith(
        takenAt: takenAt,
        skipped: false,
        snoozedUntil: null,
      );
      await _saveLogs(allLogs);

      final meds = List<Medication>.from(await _readMeds());
      final medIndex = meds.indexWhere((m) => m.id == log.medicationId);
      if (medIndex >= 0) {
        final med = meds[medIndex];
        if (med.remainingStock > 0) {
          meds[medIndex] = med.copyWith(remainingStock: med.remainingStock - 1);
          await _saveMedications(meds);
        }
      }
    });
  }

  /// Volta a dose tomada ou pulada por engano para pendente. Dose tomada
  /// devolve 1 ao estoque (até o total). Dose vinda do app Saúde fica como
  /// está: o Lumen não apaga registro de lá. Devolve `true` quando desfez.
  Future<bool> undoDose(String logId) {
    return _synchronized(() async {
      final allLogs = List<MedicationLog>.from(_readLogs());
      final index = allLogs.indexWhere((l) => l.id == logId);
      if (index < 0) return false;
      final log = allLogs[index];
      if (!log.canUndo) return false;
      allLogs[index] = log.resetToPending();
      await _saveLogs(allLogs);

      if (!log.isTaken) return true;
      final meds = List<Medication>.from(await _readMeds());
      final medIndex = meds.indexWhere((m) => m.id == log.medicationId);
      if (medIndex >= 0) {
        final med = meds[medIndex];
        final restored = med.remainingStock + 1;
        if (med.totalStock <= 0 || restored <= med.totalStock) {
          meds[medIndex] = med.copyWith(remainingStock: restored);
          await _saveMedications(meds);
        }
      }
      return true;
    });
  }

  /// "Vou tomar": guarda a hora do toque sem marcar a dose.
  Future<void> acknowledgeLog(String logId, DateTime at) {
    return _synchronized(() async {
      final allLogs = List<MedicationLog>.from(_readLogs());
      final index = allLogs.indexWhere((l) => l.id == logId);
      if (index < 0) return;
      final log = allLogs[index];
      if (log.isTaken || log.skipped) return;
      allLogs[index] = MedicationLog(
        id: log.id,
        medicationId: log.medicationId,
        medicationName: log.medicationName,
        scheduledTime: log.scheduledTime,
        source: log.source,
        acknowledgedAt: log.acknowledgedAt ?? at,
      );
      await _saveLogs(allLogs);
    });
  }

  Future<void> snoozeLog(String logId, int minutes) {
    return _synchronized(() async {
      final allLogs = List<MedicationLog>.from(_readLogs());
      final index = allLogs.indexWhere((l) => l.id == logId);
      if (index < 0) return;
      final snoozed = DateTime.now().add(Duration(minutes: minutes));
      allLogs[index] = allLogs[index].copyWith(snoozedUntil: snoozed);
      await _saveLogs(allLogs);
    });
  }

  Future<void> skipLog(String logId, String reason) {
    return _synchronized(() async {
      final allLogs = List<MedicationLog>.from(_readLogs());
      final index = allLogs.indexWhere((l) => l.id == logId);
      if (index < 0) return;
      final log = allLogs[index];
      allLogs[index] = MedicationLog(
        id: log.id,
        medicationId: log.medicationId,
        medicationName: log.medicationName,
        scheduledTime: log.scheduledTime,
        takenAt: log.takenAt,
        skipped: true,
        skipReason: reason,
        source: log.source,
      );
      await _saveLogs(allLogs);
    });
  }

  Future<void> addExternalLog(MedicationLog log) {
    return _synchronized(() async {
      final allLogs = List<MedicationLog>.from(_readLogs());
      final exists = allLogs.any(
        (l) =>
            l.medicationId == log.medicationId &&
            _sameMinute(l.scheduledTime, log.scheduledTime),
      );
      if (exists) return;
      allLogs.add(log);
      await _saveLogs(allLogs);
    });
  }

  /// Grava o merge das doses do app Saúde: troca os logs atualizados,
  /// acrescenta os novos e acerta o estoque pela diferença de doses tomadas.
  Future<void> applyHealthDoses(HealthDoseMerge merge) {
    if (merge.isEmpty) return Future<void>.value();
    return _synchronized(() async {
      final allLogs = List<MedicationLog>.from(_readLogs());
      final stockDelta = <String, int>{};
      void countTaken(String medicationId, bool wasTaken, bool isTaken) {
        final delta = (isTaken ? 1 : 0) - (wasTaken ? 1 : 0);
        if (delta == 0) return;
        stockDelta[medicationId] = (stockDelta[medicationId] ?? 0) + delta;
      }

      for (final log in merge.updated) {
        final index = allLogs.indexWhere((l) => l.id == log.id);
        if (index < 0) continue;
        countTaken(log.medicationId, allLogs[index].isTaken, log.isTaken);
        allLogs[index] = log;
      }
      for (final log in merge.added) {
        final exists = allLogs.any(
          (l) =>
              l.id == log.id ||
              (l.medicationId == log.medicationId &&
                  _sameMinute(l.scheduledTime, log.scheduledTime)),
        );
        if (exists) continue;
        countTaken(log.medicationId, false, log.isTaken);
        allLogs.add(log);
      }
      await _saveLogs(allLogs);
      if (stockDelta.isEmpty) return;

      final meds = List<Medication>.from(await _readMeds());
      for (final entry in stockDelta.entries) {
        final index = meds.indexWhere((m) => m.id == entry.key);
        if (index < 0) continue;
        final med = meds[index];
        final ceiling = med.totalStock > med.remainingStock
            ? med.totalStock
            : med.remainingStock;
        meds[index] = med.copyWith(
          remainingStock: (med.remainingStock - entry.value).clamp(0, ceiling),
        );
      }
      await _saveMedications(meds);
    });
  }

  bool _sameMinute(DateTime a, DateTime b) {
    return a.year == b.year &&
        a.month == b.month &&
        a.day == b.day &&
        a.hour == b.hour &&
        a.minute == b.minute;
  }

  Future<List<Medication>> _readMeds() async {
    final raw = _prefs.getString(_medsKey);
    final fingerprint = raw ?? '';
    final cached = _medsCache;
    if (cached != null && _medsRawFingerprint == fingerprint) return cached;

    final read = decodeStoredJsonList<Medication>(raw, (map) {
      try {
        return Medication.fromMap(map);
      } catch (_) {
        return null;
      }
    });
    if (read.unreadable) {
      _preserveUnreadableMeds = true;
      _medsCache = const [];
      _medsRawFingerprint = fingerprint;
      return _medsCache!;
    }
    _preserveUnreadableMeds = false;
    _medsCache = read.items;
    _medsRawFingerprint = fingerprint;
    return read.items;
  }

  List<MedicationLog> _readLogs() {
    final raw = _prefs.getString(_logsKey);
    final fingerprint = raw ?? '';
    final cached = _logsCache;
    if (cached != null && _logsRawFingerprint == fingerprint) return cached;

    final read = decodeStoredJsonList<MedicationLog>(raw, (map) {
      try {
        return MedicationLog.fromMap(map);
      } catch (_) {
        return null;
      }
    });
    if (read.unreadable) {
      _preserveUnreadableLogs = true;
      _logsCache = const [];
      _logsRawFingerprint = fingerprint;
      return _logsCache!;
    }
    _preserveUnreadableLogs = false;
    _logsCache = read.items;
    _logsRawFingerprint = fingerprint;
    return read.items;
  }

  Future<void> _saveMedications(List<Medication> list) async {
    final blocked = storedJsonListBlobIsUnreadable(_prefs.getString(_medsKey));
    _preserveUnreadableMeds = blocked;
    if (blocked) return;
    final encoded = encodeStoredJsonList(list.map((m) => m.toMap()));
    await _prefs.setString(_medsKey, encoded);
    _medsCache = List<Medication>.from(list);
    _medsRawFingerprint = encoded;
  }

  Future<void> _saveLogs(List<MedicationLog> list) async {
    final blocked = storedJsonListBlobIsUnreadable(_prefs.getString(_logsKey));
    _preserveUnreadableLogs = blocked;
    if (blocked) return;
    final encoded = encodeStoredJsonList(list.map((l) => l.toMap()));
    await _prefs.setString(_logsKey, encoded);
    _logsCache = List<MedicationLog>.from(list);
    _logsRawFingerprint = encoded;
  }
}
