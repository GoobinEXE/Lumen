import 'package:url_launcher/url_launcher.dart';

/// Telefone e páginas do Acalmar agora. `false` quando o aparelho não abre.
class CalmLauncher {
  const CalmLauncher();

  static const samu = '192';
  static const cvv = '188';

  /// Sem `canLaunchUrl`: no Android ele nega `tel:` fora de `queries` mesmo
  /// com telefone. Quem responde é a própria tentativa.
  Future<bool> call(String number) =>
      _open(Uri(scheme: 'tel', path: number), LaunchMode.platformDefault);

  Future<bool> openPage(Uri page) =>
      _open(page, LaunchMode.externalApplication);

  Future<bool> _open(Uri uri, LaunchMode mode) async {
    try {
      return await launchUrl(uri, mode: mode);
    } catch (_) {
      return false;
    }
  }
}
