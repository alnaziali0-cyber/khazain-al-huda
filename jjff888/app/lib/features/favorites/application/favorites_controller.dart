import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/storage/app_preferences.dart';
import '../../../core/database/database_providers.dart';
import '../domain/favorite_item.dart';

const _favoritesStorageKey = 'khazaen.favorites.v1';

final initialFavoritesProvider = Provider<List<FavoriteItem>>((ref) => const []);

final favoritesProvider = StateNotifierProvider<FavoritesController, List<FavoriteItem>>((ref) {
  return FavoritesController(
    ref.watch(appPreferencesProvider),
    ref.watch(initialFavoritesProvider),
    onLocalChange: (item, deleted) async {
      try {
        final database = await ref.read(khazaenDatabaseProvider.future);
        await database.enqueueSyncOperation(
          entityType: 'favorite',
          recordId: item.id,
          action: deleted ? 'delete' : 'upsert',
          payload: deleted ? null : item.toJson(),
        );
      } on Object {
        // Keep favorites usable when local database initialization is unavailable.
        // A later local change will attempt to enqueue the latest snapshot again.
      }
    },
  );
});

typedef FavoriteSyncChange = Future<void> Function(FavoriteItem item, bool deleted);

class FavoritesController extends StateNotifier<List<FavoriteItem>> {
  FavoritesController(
    this._preferences,
    List<FavoriteItem> initialItems, {
    FavoriteSyncChange? onLocalChange,
  })  : _onLocalChange = onLocalChange,
        super(List.unmodifiable(initialItems));

  final AppPreferences _preferences;
  final FavoriteSyncChange? _onLocalChange;
  Future<void> _writeQueue = Future<void>.value();

  bool contains(String id) => state.any((item) => item.id == id);

  Future<void> save(FavoriteItem item) async {
    if (contains(item.id)) return;
    state = List.unmodifiable([...state, item]);
    await _persist();
    await _queueSync(item, deleted: false);
  }

  Future<void> remove(String id) async {
    if (!contains(id)) return;
    final removed = state.firstWhere((item) => item.id == id);
    state = List.unmodifiable(state.where((item) => item.id != id));
    await _persist();
    await _queueSync(removed, deleted: true);
  }

  Future<void> toggle(FavoriteItem item) async {
    if (contains(item.id)) {
      await remove(item.id);
    } else {
      await save(item);
    }
  }

  Future<void> applyRemoteUpsert(FavoriteItem item) async {
    final next = <String, FavoriteItem>{for (final current in state) current.id: current};
    next[item.id] = item;
    state = List.unmodifiable(next.values);
    await _persist();
  }

  Future<void> applyRemoteDelete(String id) async {
    if (!contains(id)) return;
    state = List.unmodifiable(state.where((item) => item.id != id));
    await _persist();
  }

  Future<void> _queueSync(FavoriteItem item, {required bool deleted}) async {
    try {
      await _onLocalChange?.call(item, deleted);
    } on Object {
      // Local state remains authoritative on this device if the sync queue fails.
    }
  }

  Future<void> _persist() {
    final snapshot = state.map((item) => item.encode()).toList(growable: false);
    _writeQueue = _writeQueue.catchError((Object _) {}).then((_) async {
      await _preferences.setStringList(_favoritesStorageKey, snapshot);
    });
    return _writeQueue;
  }
}
