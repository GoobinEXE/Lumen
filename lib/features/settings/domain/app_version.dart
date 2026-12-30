/// Versão do app mostrada em Sobre. Espelha `version:` do `pubspec.yaml`;
/// `test/app_version_test.dart` falha se os dois divergirem.
class AppVersion {
  const AppVersion._();

  static const String name = '1.3.0';
  static const int build = 25;

  /// Ano do primeiro lançamento, para o aviso de copyright.
  static const int copyrightSince = 2026;
}
