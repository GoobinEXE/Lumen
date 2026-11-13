/// Fonte de saúde escolhida pela pessoa no Android.
///
/// `automatic` usa o Samsung Health quando o SDK conecta e cai no Health
/// Connect no resto. As outras duas fixam a fonte; se a escolhida não estiver
/// pronta no aparelho, o app usa o Health Connect.
enum HealthSourcePreference {
  automatic,
  samsungHealth,
  healthConnect;

  /// Chave de prefs; ausente = [automatic].
  static const String prefsKey = 'noa_android_health_source_v1';

  static HealthSourcePreference fromName(String? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return automatic;
  }
}
