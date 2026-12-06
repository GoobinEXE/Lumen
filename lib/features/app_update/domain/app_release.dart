/// Versão publicada no `latest.json` do site do Prism (contrato `schema: 1`).
/// Só o build do APK distribuído pelo site lê este arquivo.
class AppRelease {
  const AppRelease({
    required this.version,
    required this.build,
    required this.minSupportedBuild,
    required this.pageUrl,
    required this.apkUrl,
    this.releasedAt,
    this.notesPt = const [],
    this.notesEn = const [],
  });

  /// Identificador esperado em `app`; outro valor invalida o arquivo.
  static const String appId = 'dev.prism.lumen';

  final String version;
  final int build;
  final int minSupportedBuild;
  final String pageUrl;
  final String apkUrl;
  final DateTime? releasedAt;
  final List<String> notesPt;
  final List<String> notesEn;

  /// Notas no idioma ativo; fora do português, o inglês.
  List<String> notesFor(String languageCode) =>
      languageCode == 'pt' ? notesPt : notesEn;

  /// Situação do build instalado diante desta versão.
  AppUpdateStatus statusFor(int installedBuild) {
    if (build <= installedBuild) return AppUpdateStatus.upToDate;
    if (installedBuild < minSupportedBuild) return AppUpdateStatus.required;
    return AppUpdateStatus.available;
  }

  Map<String, dynamic> toMap() => {
    'schema': 1,
    'app': appId,
    'version': version,
    'build': build,
    'minSupportedBuild': minSupportedBuild,
    'pageUrl': pageUrl,
    'apkUrl': apkUrl,
    'releasedAt': releasedAt == null
        ? null
        : '${releasedAt!.year.toString().padLeft(4, '0')}-'
              '${releasedAt!.month.toString().padLeft(2, '0')}-'
              '${releasedAt!.day.toString().padLeft(2, '0')}',
    'notes': {'pt': notesPt, 'en': notesEn},
  };

  /// Lê o JSON do site. Devolve nulo para arquivo de outro app, de outro
  /// schema, sem build válido ou com link que não seja https.
  static AppRelease? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    if (map['schema'] != 1 || map['app'] != appId) return null;
    final version = map['version'];
    final build = map['build'];
    final pageUrl = map['pageUrl'];
    final apkUrl = map['apkUrl'];
    if (version is! String || build is! int || build <= 0) return null;
    if (!_isHttps(pageUrl) || !_isHttps(apkUrl)) return null;
    final minSupported = map['minSupportedBuild'];
    final notes = map['notes'];
    return AppRelease(
      version: version,
      build: build,
      minSupportedBuild: minSupported is int ? minSupported : 0,
      pageUrl: pageUrl as String,
      apkUrl: apkUrl as String,
      releasedAt: DateTime.tryParse(map['releasedAt'] as String? ?? ''),
      notesPt: _stringList(notes is Map ? notes['pt'] : null),
      notesEn: _stringList(notes is Map ? notes['en'] : null),
    );
  }

  static bool _isHttps(Object? value) =>
      value is String && Uri.tryParse(value)?.scheme == 'https';

  static List<String> _stringList(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is String && item.trim().isNotEmpty) item.trim(),
    ];
  }
}

enum AppUpdateStatus {
  upToDate,

  /// Há versão nova; a instalada continua valendo.
  available,

  /// O build instalado está abaixo do mínimo suportado.
  required,
}
