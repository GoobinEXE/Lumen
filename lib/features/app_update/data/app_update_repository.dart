import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/app_release.dart';

/// Busca o `latest.json` do site do Prism e guarda a última resposta.
///
/// Só baixa um arquivo público; não envia nenhum dado da pessoa (sem
/// cabeçalho próprio, sem parâmetro na URL). No máximo uma busca por dia,
/// fora a pedida à mão em Ajustes.
class AppUpdateRepository {
  AppUpdateRepository(
    this._prefs, {
    Future<String?> Function(Uri uri)? fetch,
    DateTime Function()? now,
  }) : _fetch = fetch ?? _httpGet,
       _now = now ?? DateTime.now;

  static final Uri latestUri = Uri.parse(
    'https://goobinexe.github.io/prism-site/lumen/latest.json',
  );

  static const String enabledKey = 'noa_app_update_enabled_v1';
  static const String checkedAtKey = 'noa_app_update_checked_v1';
  static const String latestKey = 'noa_app_update_latest_v1';
  static const String dismissedKey = 'noa_app_update_dismissed_v1';
  static const Duration interval = Duration(hours: 24);

  final SharedPreferences _prefs;
  final Future<String?> Function(Uri uri) _fetch;
  final DateTime Function() _now;

  /// Ligado por padrão; a pessoa desliga em Ajustes.
  bool get enabled => _prefs.getBool(enabledKey) ?? true;

  Future<void> setEnabled(bool value) => _prefs.setBool(enabledKey, value);

  /// Build cujo aviso a pessoa dispensou com "Agora não".
  int? get dismissedBuild => _prefs.getInt(dismissedKey);

  Future<void> dismiss(int build) => _prefs.setInt(dismissedKey, build);

  /// Última versão lida do site, se houver.
  AppRelease? get cached {
    final raw = _prefs.getString(latestKey);
    if (raw == null) return null;
    try {
      return AppRelease.tryParse(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  bool get _due {
    final last = DateTime.tryParse(_prefs.getString(checkedAtKey) ?? '');
    return last == null || _now().difference(last) >= interval;
  }

  /// Versão publicada. Sem [force], só vai à rede quando passou um dia da
  /// última busca; falha de rede devolve o que já estava guardado.
  Future<AppRelease?> latest({bool force = false}) async {
    if (!enabled && !force) return cached;
    if (!force && !_due) return cached;
    final body = await _fetch(latestUri);
    if (body == null) return cached;
    final AppRelease? release;
    try {
      release = AppRelease.tryParse(jsonDecode(body));
    } catch (_) {
      return cached;
    }
    await _prefs.setString(checkedAtKey, _now().toIso8601String());
    if (release == null) return cached;
    await _prefs.setString(latestKey, jsonEncode(release.toMap()));
    return release;
  }

  static Future<String?> _httpGet(Uri uri) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(uri);
      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      if (response.statusCode != HttpStatus.ok) {
        await response.drain<void>();
        return null;
      }
      return await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
