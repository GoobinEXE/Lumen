import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../integrations/health/health_source_preference.dart';

/// Fonte de saúde escolhida em Ajustes (Android). Ausente = automático.
class HealthSourcePreferenceNotifier
    extends StateNotifier<HealthSourcePreference> {
  HealthSourcePreferenceNotifier(this._prefs)
    : super(
        HealthSourcePreference.fromName(
          _prefs.getString(HealthSourcePreference.prefsKey),
        ),
      );

  final SharedPreferences _prefs;

  Future<void> set(HealthSourcePreference value) async {
    if (value == HealthSourcePreference.automatic) {
      await _prefs.remove(HealthSourcePreference.prefsKey);
    } else {
      await _prefs.setString(HealthSourcePreference.prefsKey, value.name);
    }
    state = value;
  }
}
