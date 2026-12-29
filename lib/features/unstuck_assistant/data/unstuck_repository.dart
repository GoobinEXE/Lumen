import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../../core/persistence/local_list_store.dart';
import '../domain/unstuck_context.dart';
import '../domain/unstuck_session.dart';

const unstuckSessionsKey = 'noa_unstuck_sessions_v1';

/// Guarda até 400 aberturas do Des-Trava (mais ou menos um ano de uso diário).
class UnstuckRepository {
  UnstuckRepository(SharedPreferences prefs)
    : _store = LocalListStore<UnstuckSession>(
        prefs: prefs,
        key: unstuckSessionsKey,
        fromMap: UnstuckSession.fromMap,
        toMap: (s) => s.toMap(),
      );

  final LocalListStore<UnstuckSession> _store;
  static const _uuid = Uuid();
  static const _cap = 400;

  List<UnstuckSession> readSync() => _store.readSync();

  Future<UnstuckSession> start(
    DateTime at, {
    DateTime? day,
    UnstuckContext? context,
  }) async {
    final session = UnstuckSession(
      id: _uuid.v4(),
      startedAt: at,
      assignedDay: day,
      context: context,
    );
    await _store.update((all) {
      all.add(session);
      return all.length > _cap ? all.sublist(all.length - _cap) : all;
    });
    return session;
  }

  Future<void> markCompleted(String id) =>
      _change(id, (session) => session.copyWith(completed: true));

  Future<void> setContext(String id, UnstuckContext context) =>
      _change(id, (session) => session.copyWith(context: context));

  Future<void> _change(
    String id,
    UnstuckSession Function(UnstuckSession session) change,
  ) =>
      _store.update((all) => [for (final s in all) s.id == id ? change(s) : s]);
}
