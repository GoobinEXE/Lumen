import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// De onde veio o app instalado. O APK do site do Prism é gerado com
/// `--dart-define=LUMEN_SIDELOAD=true` (ver `tool/release.sh`); o AAB da Play
/// e o build do iPhone ficam sem a flag, porque a loja cuida da atualização.
class AppDistribution {
  const AppDistribution._();

  static const bool sideload = bool.fromEnvironment('LUMEN_SIDELOAD');

  /// Só o APK do site no Android procura versão nova.
  static bool get checksForUpdates =>
      sideload && defaultTargetPlatform == TargetPlatform.android;
}

/// Abre a página de download no navegador do sistema.
class AppUpdateLauncher {
  const AppUpdateLauncher();

  Future<bool> open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') return false;
    try {
      if (!await canLaunchUrl(uri)) return false;
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
