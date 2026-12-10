import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/persistence/async_mutex.dart';
import '../domain/cycle.dart';

const cycleEnabledKey = 'noa_cycle_enabled_v1';
const cycleStartsKey = 'noa_cycle_starts_v1';

/// A pessoa já respondeu se quer acompanhar o ciclo (sim ou agora não).
const cyclePromptAnsweredKey = 'noa_cycle_prompt_answered_v1';

/// Ciclo opt-in, só no aparelho. Nada vai ao app de saúde nem ao export
/// sem a pessoa ligar.
class CycleRepository {
  CycleRepository(this._prefs);

  final SharedPreferences _prefs;

  bool get enabled => _prefs.getBool(cycleEnabledKey) ?? false;

  Future<void> setEnabled(bool value) async {
    await _prefs.setBool(cycleEnabledKey, value);
    await _prefs.setBool(cyclePromptAnsweredKey, true);
  }

  bool get promptAnswered => _prefs.getBool(cyclePromptAnsweredKey) ?? false;

  /// "Agora não": a pergunta do Dia não volta; o Perfil continua oferecendo.
  Future<void> dismissPrompt() => _prefs.setBool(cyclePromptAnsweredKey, true);

  List<DateTime> readStarts() {
    final raw = _prefs.getString(cycleStartsKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return normalizeCycleStarts([
        for (final item in decoded)
          if (DateTime.tryParse('$item') case final DateTime d) d,
      ]);
    } catch (_) {
      return const [];
    }
  }

  /// Texto salvo que não é lista fica como está (não grava por cima).
  bool get _storedIsReadable {
    final raw = _prefs.getString(cycleStartsKey);
    if (raw == null || raw.isEmpty) return true;
    try {
      return jsonDecode(raw) is List;
    } catch (_) {
      return false;
    }
  }

  Future<List<DateTime>> _write(List<DateTime> starts) async {
    if (!_storedIsReadable) return readStarts();
    final sorted = normalizeCycleStarts(starts);
    await _prefs.setString(
      cycleStartsKey,
      jsonEncode([
        for (final d in sorted)
          '${d.year.toString().padLeft(4, '0')}-'
              '${d.month.toString().padLeft(2, '0')}-'
              '${d.day.toString().padLeft(2, '0')}',
      ]),
    );
    return sorted;
  }

  Future<List<DateTime>> addStart(DateTime day) => PersistenceLocks.dayTools
      .synchronized(() => _write([...readStarts(), day]));

  Future<List<DateTime>> removeStart(DateTime day) =>
      PersistenceLocks.dayTools.synchronized(() {
        final target = DateTime(day.year, day.month, day.day);
        return _write([
          for (final d in readStarts())
            if (d != target) d,
        ]);
      });
}
