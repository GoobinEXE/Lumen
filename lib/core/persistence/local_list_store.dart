import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'async_mutex.dart';
import 'stored_json.dart';

/// Lista JSON numa chave `noa_*`, com a mesma regra dos repositórios grandes:
/// texto ilegível nunca é trocado por uma lista vazia.
class LocalListStore<T> {
  LocalListStore({
    required SharedPreferences prefs,
    required this.key,
    required this.fromMap,
    required this.toMap,
  }) : _prefs = prefs;

  final SharedPreferences _prefs;
  final String key;
  final T? Function(Map<String, dynamic> map) fromMap;
  final Map<String, dynamic> Function(T item) toMap;

  Future<R> _locked<R>(Future<R> Function() action) =>
      PersistenceLocks.dayTools.synchronized(action);

  List<T> readSync() =>
      decodeStoredJsonList<T>(_prefs.getString(key), fromMap).items;

  Future<List<T>> read() => _locked(() async => readSync());

  /// Lê, transforma e grava numa volta só. Volta a lista gravada, ou a lida
  /// quando o texto salvo não pôde ser lido (nada é gravado nesse caso).
  Future<List<T>> update(List<T> Function(List<T> current) change) {
    return _locked(() async {
      final read = decodeStoredJsonList<T>(_prefs.getString(key), fromMap);
      if (read.unreadable) return read.items;
      final next = change(List<T>.from(read.items));
      await _prefs.setString(
        key,
        jsonEncode([for (final item in next) toMap(item)]),
      );
      return next;
    });
  }
}
