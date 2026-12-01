import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/app_preferences.dart';
import '../../../core/database/database_providers.dart';

const _tasbihStorageKey = 'khazaen.tasbih.count';

final initialTasbihCountProvider = Provider<int>((ref) => 0);

final tasbihCountProvider = StateNotifierProvider<TasbihController, int>((ref) {
  return TasbihController(
    ref.watch(appPreferencesProvider),
    ref.watch(initialTasbihCountProvider),
    onLocalChange: (count) async {
      try {
        final database = await ref.read(khazaenDatabaseProvider.future);
        await database.enqueueSyncOperation(
          entityType: 'tasbih_state',
          recordId: 'main',
          action: 'upsert',
          payload: {'count': count},
        );
      } on Object {
        // Tasbih remains functional even when the sync outbox is unavailable.
      }
    },
  );
});

class TasbihController extends StateNotifier<int> {
  TasbihController(
    this._preferences,
    int initialCount, {
    Future<void> Function(int count)? onLocalChange,
  })  : _onLocalChange = onLocalChange,
        super(initialCount < 0 ? 0 : initialCount);

  final AppPreferences _preferences;
  final Future<void> Function(int count)? _onLocalChange;
  Future<void> _writeQueue = Future<void>.value();

  Future<void> increment() async {
    if (state < 999999) state++;
    await _persist();
  }

  Future<void> reset() async {
    state = 0;
    await _persist();
  }

  Future<void> applyRemoteCount(int count) async {
    state = count.clamp(0, 999999).toInt();
    await _persist(sync: false);
  }

  Future<void> _persist({bool sync = true}) {
    final snapshot = state;
    _writeQueue = _writeQueue.catchError((Object _) {}).then((_) async {
      await _preferences.setInt(_tasbihStorageKey, snapshot);
    });
    if (sync && _onLocalChange != null) {
      _writeQueue = _writeQueue.then((_) async {
        try {
          await _onLocalChange!(snapshot);
        } on Object {
          // Local count is already persisted; retry can occur on the next change.
        }
      });
    }
    return _writeQueue;
  }
}
