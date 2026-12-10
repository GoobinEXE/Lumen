/// Versão do app mostrada em Sobre. Espelha `version:` do `pubspec.yaml`;
/// `test/app_version_test.dart` falha se os dois divergirem.
class AppVersion {
  const AppVersion._();

  static const String name = '1.1.0';
  static const int build = 22;

  /// Ano do primeiro lançamento, para o aviso de copyright.
  static const int copyrightSince = 2026;
}
