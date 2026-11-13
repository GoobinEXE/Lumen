/// Versão do app mostrada em Sobre. Espelha `version:` do `pubspec.yaml`;
/// `test/app_version_test.dart` falha se os dois divergirem.
class AppVersion {
  const AppVersion._();

  static const String name = '0.7.6';
  static const int build = 17;

  /// Ano do primeiro lançamento, para o aviso de copyright.
  static const int copyrightSince = 2026;
}
