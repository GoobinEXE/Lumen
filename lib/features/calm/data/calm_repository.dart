import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../core/persistence/local_list_store.dart';
import '../domain/calm_session.dart';
import '../domain/calm_settings.dart';
import '../domain/calm_technique.dart';

const calmSessionsKey = 'noa_calm_sessions_v1';
const calmSettingsKey = 'noa_calm_settings_v1';

/// Sessões do Acalmar agora (até 400, como o Primeiro passo) e as escolhas da
/// pessoa.
class CalmRepository {
  CalmRepository(this._prefs)
    : _store = LocalListStore<CalmSession>(
        prefs: _prefs,
        key: calmSessionsKey,
        fromMap: CalmSession.fromMap,
        toMap: (s) => s.toMap(),
      );

  final SharedPreferences _prefs;
  final LocalListStore<CalmSession> _store;
  static const _uuid = Uuid();
  static const cap = 400;

  List<CalmSession> readSync() => _store.readSync();

  Future<String> start(
    DateTime at, {
    required DateTime day,
    required CalmTechnique technique,
  }) async {
    final session = CalmSession(
      id: _uuid.v4(),
      startedAt: at,
      assignedDay: day,
      technique: technique,
    );
    await _store.update((all) {
      all.add(session);
      return all.length > cap ? all.sublist(all.length - cap) : all;
    });
    return session.id;
  }

  Future<void> markCompleted(String id) =>
      _change(id, (s) => s.copyWith(completed: true));

  Future<void> setAnswer(String id, CalmAnswer answer) =>
      _change(id, (s) => s.copyWith(answer: answer));

  Future<void> _change(String id, CalmSession Function(CalmSession) change) =>
      _store.update((all) => [for (final s in all) s.id == id ? change(s) : s]);

  /// Texto ilegível lê as escolhas padrão: a tela precisa abrir.
  CalmSettings readSettings() {
    final raw = _prefs.getString(calmSettingsKey);
    if (raw == null || raw.isEmpty) return const CalmSettings();
    try {
      return CalmSettings.fromMap(jsonDecode(raw));
    } catch (_) {
      return const CalmSettings();
    }
  }

  Future<void> saveSettings(CalmSettings settings) =>
      _prefs.setString(calmSettingsKey, jsonEncode(settings.toMap()));
}
