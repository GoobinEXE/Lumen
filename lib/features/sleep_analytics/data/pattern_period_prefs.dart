import 'package:shared_preferences/shared_preferences.dart';

const patternPeriodKey = 'noa_patterns_period_v1';

/// Períodos que a tela Seus padrões oferece.
const patternPeriodChoices = <int>[14, 30, 90];
const defaultPatternPeriod = 30;

int readPatternPeriod(SharedPreferences prefs) {
  final stored = prefs.getInt(patternPeriodKey);
  return patternPeriodChoices.contains(stored) ? stored! : defaultPatternPeriod;
}

Future<void> writePatternPeriod(SharedPreferences prefs, int days) =>
    prefs.setInt(patternPeriodKey, days);
