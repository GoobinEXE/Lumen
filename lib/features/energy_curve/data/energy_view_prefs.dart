import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/energy_view.dart';

const energyViewKey = 'noa_energy_view_v1';

EnergyView readEnergyView(SharedPreferences prefs) {
  final raw = prefs.getString(energyViewKey);
  if (raw == null || raw.isEmpty) return const EnergyView();
  try {
    final map = jsonDecode(raw);
    return map is Map<String, dynamic>
        ? EnergyView.fromMap(map)
        : const EnergyView();
  } catch (_) {
    return const EnergyView();
  }
}

Future<void> writeEnergyView(SharedPreferences prefs, EnergyView view) =>
    prefs.setString(energyViewKey, jsonEncode(view.toMap()));
