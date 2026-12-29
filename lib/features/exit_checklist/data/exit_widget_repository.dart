import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/persistence/async_mutex.dart';
import '../domain/exit_widget.dart';

/// Itens e ordem do widget "Cadê minhas coisas?" da tela de início.
const exitWidgetKey = 'noa_exit_widget_v1';

class ExitWidgetRepository {
  ExitWidgetRepository(this._prefs);

  final SharedPreferences _prefs;

  ExitWidgetConfig read() {
    final raw = _prefs.getString(exitWidgetKey);
    if (raw == null || raw.isEmpty) return ExitWidgetConfig();
    try {
      return ExitWidgetConfig.fromMap(jsonDecode(raw));
    } catch (_) {
      return ExitWidgetConfig();
    }
  }

  Future<void> save(ExitWidgetConfig config) =>
      PersistenceLocks.dayTools.synchronized(
        () => _prefs.setString(exitWidgetKey, jsonEncode(config.toMap())),
      );
}
