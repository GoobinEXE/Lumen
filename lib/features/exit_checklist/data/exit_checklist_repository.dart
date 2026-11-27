import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/persistence/async_mutex.dart';
import '../domain/exit_checklist.dart';

const exitChecklistKey = 'noa_exit_checklist_v1';

class ExitChecklistRepository {
  ExitChecklistRepository(this._prefs);

  final SharedPreferences _prefs;

  ExitChecklistState read(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final raw = _prefs.getString(exitChecklistKey);
    if (raw == null || raw.isEmpty) return ExitChecklistState(day: today);
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final state = ExitChecklistState.fromMap(decoded);
        if (state != null) return state.forDay(now);
      }
    } catch (_) {}
    return ExitChecklistState(day: today);
  }

  Future<void> save(ExitChecklistState state) =>
      PersistenceLocks.dayTools.synchronized(
        () => _prefs.setString(exitChecklistKey, jsonEncode(state.toMap())),
      );
}
