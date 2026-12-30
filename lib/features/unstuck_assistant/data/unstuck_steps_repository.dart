import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/persistence/async_mutex.dart';
import '../domain/unstuck_context.dart';
import '../domain/unstuck_own_steps.dart';

const unstuckStepsKey = 'noa_unstuck_steps_v1';

/// Onde o texto que não pôde ser lido fica guardado quando a pessoa escreve
/// passos novos.
const unstuckStepsUnreadableKey = 'noa_unstuck_steps_v1_unreadable';

/// Passos do Des-Trava escritos pela pessoa, por situação, num JSON só.
class UnstuckStepsRepository {
  UnstuckStepsRepository(this._prefs);

  final SharedPreferences _prefs;

  Map<UnstuckContext, UnstuckOwnSteps> readSync() {
    final stored = _decode(_prefs.getString(unstuckStepsKey)) ?? const {};
    final steps = <UnstuckContext, UnstuckOwnSteps>{};
    for (final context in UnstuckContext.values) {
      final own = UnstuckOwnSteps.fromMap(stored[context.name]);
      if (!own.isEmpty) steps[context] = own;
    }
    return steps;
  }

  /// Grava as situações de [steps]; as outras ficam como estão. Situação sem
  /// texto volta aos passos do Lumen.
  Future<void> save(Map<UnstuckContext, UnstuckOwnSteps> steps) {
    return PersistenceLocks.dayTools.synchronized(() async {
      final raw = _prefs.getString(unstuckStepsKey);
      var stored = _decode(raw);
      if (stored == null) {
        if (steps.values.every((own) => own.isEmpty)) return;
        await _prefs.setString(unstuckStepsUnreadableKey, raw!);
        stored = {};
      }
      for (final MapEntry(key: context, value: own) in steps.entries) {
        if (own.isEmpty) {
          stored.remove(context.name);
        } else {
          stored[context.name] = own.toMap();
        }
      }
      await _prefs.setString(unstuckStepsKey, jsonEncode(stored));
    });
  }

  /// `null` quando o texto salvo não é um mapa JSON.
  static Map<String, dynamic>? _decode(String? raw) {
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }
}
