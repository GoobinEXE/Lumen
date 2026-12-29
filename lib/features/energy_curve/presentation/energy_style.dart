import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:noa/l10n/app_localizations.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/localization/l10n_labels.dart';
import '../../../core/theme/app_colors.dart';
import '../../routine_mood/domain/mood_entry.dart';
import '../domain/energy_filter.dart';
import '../domain/energy_period.dart';
import '../domain/energy_view.dart';

/// Cores das séries, separadas também para quem não distingue verde e roxo.
/// A energia é linha cheia com círculo; o foco, linha tracejada com quadrado.
class EnergyPalette {
  const EnergyPalette(this.isDark);

  factory EnergyPalette.of(BuildContext context) =>
      EnergyPalette(Theme.of(context).brightness == Brightness.dark);

  final bool isDark;

  Color get energy =>
      isDark ? const Color(0xFF2BB585) : const Color(0xFF168F70);
  Color get focus => isDark ? const Color(0xFF9887EF) : const Color(0xFF6A4CE2);
  Color get sleep => isDark ? AppColors.sleepLight : const Color(0xFF5B7FB8);
  Color get medication => isDark ? AppColors.peak : const Color(0xFFB88A00);

  Color get sleepBand => sleep.withValues(alpha: isDark ? 0.26 : 0.2);
  Color get medicationBand =>
      AppColors.peak.withValues(alpha: isDark ? 0.2 : 0.24);

  Color get grid => AppColors.mutedText(isDark).withValues(alpha: 0.18);
  Color get surface => isDark ? AppColors.cardDark : AppColors.cardLight;

  Color of(EnergySeries series) => switch (series) {
    EnergySeries.energy => energy,
    EnergySeries.focus => focus,
    EnergySeries.sleep => sleep,
    EnergySeries.medication => medication,
  };
}

/// Marca da série ao lado do texto: o mesmo traço e marcador do gráfico.
class SeriesKey extends StatelessWidget {
  const SeriesKey(this.series, {super.key});

  final EnergySeries series;

  @override
  Widget build(BuildContext context) {
    final palette = EnergyPalette.of(context);
    return switch (series) {
      EnergySeries.energy || EnergySeries.focus => CustomPaint(
        size: const Size(24, 10),
        painter: _LineKeyPainter(
          color: palette.of(series),
          square: series == EnergySeries.focus,
        ),
      ),
      EnergySeries.sleep => _band(palette.sleepBand, AppIcons.sleep, context),
      EnergySeries.medication => _band(
        palette.medicationBand,
        AppIcons.medication,
        context,
      ),
    };
  }

  Widget _band(Color color, IconData icon, BuildContext context) => Container(
    width: 24,
    height: 18,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Icon(icon, size: 12, color: Theme.of(context).colorScheme.onSurface),
  );
}

class _LineKeyPainter extends CustomPainter {
  const _LineKeyPainter({required this.color, required this.square});

  final Color color;
  final bool square;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2;
    final center = Offset(size.width / 2, y);
    // As pontas do traço nos dois lados do marcador; no foco são curtas, como
    // o tracejado da linha.
    final reach = square ? 4.0 : 8.0;
    canvas.drawLine(Offset(1, y), Offset(1 + reach, y), line);
    canvas.drawLine(
      Offset(size.width - 1 - reach, y),
      Offset(size.width - 1, y),
      line,
    );
    if (square) {
      canvas.drawRect(Rect.fromCircle(center: center, radius: 4), line);
    } else {
      canvas.drawCircle(center, 4, line);
    }
  }

  @override
  bool shouldRepaint(_LineKeyPainter old) =>
      old.color != color || old.square != square;
}

/// Legenda de uma série.
class SeriesLegend extends StatelessWidget {
  const SeriesLegend({super.key, required this.series, required this.label});

  final EnergySeries series;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SeriesKey(series),
        const SizedBox(width: 6),
        Flexible(
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
      ],
    );
  }
}

String seriesLabel(AppLocalizations l10n, EnergySeries series) =>
    switch (series) {
      EnergySeries.energy => l10n.energyCurveLegendEnergy,
      EnergySeries.focus => l10n.energyCurveLegendFocus,
      EnergySeries.sleep => l10n.energyCurveLegendSleep,
      EnergySeries.medication => l10n.energyFocusMedicationSeries,
    };

String dayPartLabel(AppLocalizations l10n, DayPart part) => switch (part) {
  DayPart.morning => l10n.energyFocusPartMorning,
  DayPart.afternoon => l10n.energyFocusPartAfternoon,
  DayPart.evening => l10n.energyFocusPartEvening,
  DayPart.lateNight => l10n.energyFocusPartLateNight,
};

String moduleLabel(AppLocalizations l10n, EnergyModule module) =>
    switch (module) {
      EnergyModule.summary => l10n.energyFocusModuleSummary,
      EnergyModule.byHour => l10n.energyFocusModuleByHour,
      EnergyModule.byWeekday => l10n.energyFocusModuleByWeekday,
      EnergyModule.focusStates => l10n.energyFocusModuleFocusStates,
      EnergyModule.sleep => l10n.energyFocusModuleSleep,
      EnergyModule.checkIns => l10n.energyFocusModuleCheckIns,
    };

/// Palavra do eixo para cada nível. O foco não tem nível 3.
Map<int, String> levelWords(AppLocalizations l10n, EnergySeries series) =>
    series == EnergySeries.focus
    ? {
        1: FocusState.paralyzed.label(l10n),
        2: FocusState.scattered.label(l10n),
        4: FocusState.focused.label(l10n),
        5: FocusState.hyperfocus.label(l10n),
      }
    : {
        for (final level in EnergyLevel.values)
          level.index + 1: level.label(l10n),
      };

/// Palavra mais próxima de uma média. No foco, a média que cai no vão entre
/// Disperso e Focado diz isso, em vez de escolher um dos dois.
String levelWord(AppLocalizations l10n, EnergySeries series, double level) {
  final words = levelWords(l10n, series);
  final word = words[level.round()];
  if (word != null) return word;
  return l10n.energyFocusBetween(words[2]!, words[4]!);
}

String formatLevel(AppLocalizations l10n, double level) =>
    NumberFormat('0.0', l10n.localeName).format(level);

String formatSleepHours(AppLocalizations l10n, double hours) =>
    l10n.energyFocusHours(NumberFormat('0.#', l10n.localeName).format(hours));

String formatPeriod(
  AppLocalizations l10n,
  EnergyPeriod period,
  DateTime today,
) {
  final locale = l10n.localeName;
  final text = switch (period.kind) {
    EnergyPeriodKind.day when period.start == today => l10n.energyFocusToday(
      DateFormat.MMMd(locale).format(period.start),
    ),
    EnergyPeriodKind.day => DateFormat.yMMMEd(locale).format(period.start),
    EnergyPeriodKind.month => DateFormat.yMMMM(locale).format(period.start),
    _ => l10n.energyFocusRange(
      (period.start.year == period.end.year
              ? DateFormat.MMMd(locale)
              : DateFormat.yMMMd(locale))
          .format(period.start),
      DateFormat.yMMMd(locale).format(period.end),
    ),
  };
  return capitalize(text);
}

String capitalize(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
