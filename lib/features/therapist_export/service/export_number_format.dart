import 'package:intl/intl.dart';

/// Horas com uma casa decimal no separador do idioma: "6,5" em pt, "6.5" em en.
String formatExportHours(double hours, String locale) {
  return NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: 1,
  ).format(hours);
}
