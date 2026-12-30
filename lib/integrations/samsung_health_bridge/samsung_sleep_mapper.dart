import '../health/models/sleep_record.dart';

/// Monta as noites a partir das sessões cruas do Samsung Health Data SDK.
///
/// Regras (as mesmas do Health Connect no app):
/// - a noite conta no dia em que a pessoa acorda (hora local do aparelho);
/// - num mesmo dia vale a sessão mais longa, então cochilo não vira noite;
/// - com estágios, o total é leve + profundo + REM; sem estágios, vale a
///   duração do SDK e, na falta dela, fim menos início;
/// - sessão sem sono (total zero) ou com fim antes do início é descartada.
class SamsungSleepMapper {
  const SamsungSleepMapper._();

  static List<SleepRecord> nights(List<Map<String, dynamic>> points) {
    final byDay = <DateTime, SleepRecord>{};
    for (final point in points) {
      final night = _night(point);
      if (night == null) continue;
      final current = byDay[night.date];
      if (current == null || night.totalSleep > current.totalSleep) {
        byDay[night.date] = night;
      }
    }
    final result = byDay.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return result;
  }

  static SleepRecord? _night(Map<String, dynamic> point) {
    final startMs = (point['startMs'] as num?)?.toInt();
    final endMs = (point['endMs'] as num?)?.toInt();
    if (startMs == null || endMs == null || endMs <= startMs) return null;
    final bedtime = DateTime.fromMillisecondsSinceEpoch(startMs);
    final wake = DateTime.fromMillisecondsSinceEpoch(endMs);

    var deep = Duration.zero;
    var rem = Duration.zero;
    var light = Duration.zero;
    var awake = Duration.zero;
    final stages = (point['stages'] as List?) ?? const [];
    for (final raw in stages) {
      final stage = Map<String, dynamic>.from(raw as Map);
      final s = (stage['startMs'] as num?)?.toInt();
      final e = (stage['endMs'] as num?)?.toInt();
      if (s == null || e == null || e <= s) continue;
      final length = Duration(milliseconds: e - s);
      switch (stage['stage']) {
        case 'DEEP':
          deep += length;
        case 'REM':
          rem += length;
        case 'LIGHT':
          light += length;
        case 'AWAKE':
          awake += length;
      }
    }

    final staged = deep + rem + light;
    final reported = (point['durationMinutes'] as num?)?.toInt();
    final total = staged > Duration.zero
        ? staged
        : (reported != null && reported > 0
              ? Duration(minutes: reported)
              : wake.difference(bedtime) - awake);
    if (total <= Duration.zero) return null;

    return SleepRecord(
      date: DateTime(wake.year, wake.month, wake.day),
      bedtime: bedtime,
      wakeTime: wake,
      totalSleep: Duration(minutes: total.inMinutes),
      deepSleep: Duration(minutes: deep.inMinutes),
      remSleep: Duration(minutes: rem.inMinutes),
      lightSleep: Duration(minutes: light.inMinutes),
      awakeDuration: Duration(minutes: awake.inMinutes),
    );
  }
}
