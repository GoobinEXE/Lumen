/// Leitura de cada sinal da bateria mental (J4) contra o limiar do GDD §7.
enum BatterySignal { missing, low, ok }

/// Bateria mental sem nota única: REM da última noite e HRV mais recente,
/// cada um com o próprio limiar. O cálculo combinado espera Pesquisar mais.
class MentalBatteryReading {
  const MentalBatteryReading({
    required this.remMinutes,
    required this.hrvMs,
    required this.hrvIsRmssd,
  });

  final int? remMinutes;
  final double? hrvMs;

  /// HRV do Android (RMSSD) não se compara ao SDNN do iPhone.
  final bool hrvIsRmssd;

  static const remThresholdMinutes = 75;
  static const hrvThresholdMs = 40.0;

  BatterySignal get rem {
    final value = remMinutes;
    if (value == null) return BatterySignal.missing;
    return value < remThresholdMinutes ? BatterySignal.low : BatterySignal.ok;
  }

  BatterySignal get hrv {
    final value = hrvMs;
    if (value == null) return BatterySignal.missing;
    return value < hrvThresholdMs ? BatterySignal.low : BatterySignal.ok;
  }

  bool get isEmpty => remMinutes == null && hrvMs == null;

  /// Fração para a barra de cada sinal, 0–1, com o limiar no meio.
  static double fraction(num value, num threshold) =>
      (value / (threshold * 2)).clamp(0.0, 1.0).toDouble();
}
