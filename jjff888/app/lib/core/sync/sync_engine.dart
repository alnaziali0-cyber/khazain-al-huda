import '../database/khazaen_database.dart';
import 'sync_api_client.dart';

class SyncRunSummary {
  const SyncRunSummary({
    required this.pushed,
    required this.pulled,
    required this.conflicts,
    required this.remaining,
    required this.cursor,
  });

  final int pushed;
  final int pulled;
  final int conflicts;
  final int remaining;
  final int cursor;
}

typedef RemoteSyncApply = Future<void> Function({
  required String entityType,
  required String recordId,
  required String action,
  required Map<String, Object?>? payload,
});

class SyncEngine {
  SyncEngine({
    required this.database,
    required this.api,
    required this.applyRemote,
  });

  final KhazaenDatabase database;
  final SyncApiClient api;
  final RemoteSyncApply applyRemote;
  Future<SyncRunSummary>? _activeRun;

  Future<SyncRunSummary> synchronize() {
    final active = _activeRun;
    if (active != null) return active;
    final run = _synchronizeInternal();
    _activeRun = run;
    return run.whenComplete(() {
      if (identical(_activeRun, run)) _activeRun = null;
    });
  }

  Future<SyncRunSummary> _synchronizeInternal() async {
    if (!api.isConfigured) throw SyncApiException(api.configurationMessage);
    final userId = await api.sessionStore.userId();
    if (userId == null || userId.isEmpty || !await api.sessionStore.hasSession()) {
      throw const SyncApiException('سجّل الدخول أولاً.');
    }
    try {
      await database.bindSyncUser(userId);
    } on StateError catch (error) {
      if (error.message == 'SYNC_ACCOUNT_MISMATCH') {
        throw const SyncApiException(
          'بيانات هذا الجهاز مرتبطة بحساب آخر. استخدم خيار إعادة ربط الحساب بعد مراجعة تحذير حذف طابور المزامنة.',
        );
      }
      rethrow;
    }

    var pushed = 0;
    var pulled = 0;
    var conflicts = 0;

    while (true) {
      final outbox = await database.listSyncOutbox(limit: 100);
      if (outbox.isEmpty) break;
      final request = <Map<String, Object?>>[
        for (final item in outbox)
          {
            'operation_id': item.operationId,
            'entity_type': item.entityType,
            'record_id': item.recordId,
            'action': item.action,
            'base_version': item.baseVersion,
            'payload': item.payload,
          },
      ];

      Map<String, dynamic> response;
      try {
        response = await api.authorizedPost(
          '/api/v1/sync/push',
          data: {'operations': request},
        );
      } on Object catch (error) {
        for (final item in outbox) {
          await database.markSyncOperationFailure(item.operationId, error.toString());
        }
        rethrow;
      }

      final rawResults = response['results'];
      if (rawResults is! List) throw const SyncApiException('تنسيق استجابة المزامنة غير صالح.');
      final byOperation = <String, Map<String, dynamic>>{};
      for (final raw in rawResults) {
        if (raw is Map) {
          final result = Map<String, dynamic>.from(raw);
          final id = result['operation_id'];
          if (id is String) byOperation[id] = result;
        }
      }

      var progressedInBatch = false;
      for (final item in outbox) {
        final result = byOperation[item.operationId];
        if (result == null) {
          await database.markSyncOperationFailure(item.operationId, 'Missing operation result from API.');
          continue;
        }
        final status = result['status'];
        final version = (result['version'] as num?)?.toInt() ?? 0;
        if (status == 'applied') {
          await database.acknowledgeSyncOperation(
            operationId: item.operationId,
            entityType: item.entityType,
            recordId: item.recordId,
            serverVersion: version,
          );
          pushed++;
          progressedInBatch = true;
        } else if (status == 'conflict') {
          final serverDeleted = result['server_deleted'] == true;
          final serverPayload = result['server_payload'];
          final payload = serverPayload is Map
              ? Map<String, Object?>.from(serverPayload)
              : null;
          final action = serverDeleted || payload == null ? 'delete' : 'upsert';
          final applied = await _applyAndPersistRemote(
            entityType: item.entityType,
            recordId: item.recordId,
            action: action,
            payload: payload,
            version: version,
            userId: userId,
          );
          if (applied) {
            conflicts++;
            progressedInBatch = true;
          } else {
            // A restored/older server snapshot must not overwrite a newer local
            // version. Keep the operation pending, record the reason and stop
            // this run instead of repeatedly retrying the same conflict.
            await database.markSyncOperationFailure(
              item.operationId,
              'Server version is older than the version already known on this device; manual recovery is required.',
            );
          }
        } else {
          await database.markSyncOperationFailure(item.operationId, 'Unknown API operation status.');
        }
      }
      // Outbox is coalesced per record. If no item made progress, stop
      // instead of looping forever; errors remain visible in the pending queue.
      if (!progressedInBatch) break;
    }

    var cursor = await database.getSyncCursor(userId);
    while (true) {
      final page = await api.authorizedGet(
        '/api/v1/sync/changes',
        queryParameters: {'cursor': cursor, 'limit': 200},
      );
      final rawChanges = page['changes'];
      if (rawChanges is! List) throw const SyncApiException('تنسيق سجل التغييرات غير صالح.');
      for (final raw in rawChanges) {
        if (raw is! Map) continue;
        final change = Map<String, dynamic>.from(raw);
        final changeCursor = (change['cursor'] as num?)?.toInt();
        final entityType = change['entity_type'];
        final recordId = change['record_id'];
        final action = change['action'];
        final version = (change['version'] as num?)?.toInt();
        if (changeCursor == null || entityType is! String || recordId is! String ||
            (action != 'upsert' && action != 'delete') || version == null) {
          throw const SyncApiException('تحتوي استجابة الخادم على سجل تغيير غير صالح.');
        }
        final rawPayload = change['payload'];
        final payload = rawPayload is Map ? Map<String, Object?>.from(rawPayload) : null;
        await _applyAndPersistRemote(
          entityType: entityType,
          recordId: recordId,
          action: action as String,
          payload: payload,
          version: version,
          userId: userId,
        );
        await database.setSyncCursor(userId, changeCursor);
        cursor = changeCursor;
        pulled++;
      }
      final hasMore = page['has_more'] == true;
      if (!hasMore) break;
      if (rawChanges.isEmpty) {
        throw const SyncApiException('أعلن الخادم عن صفحات إضافية دون إرجاع تغييرات؛ أُوقفت المزامنة لحماية البيانات.');
      }
    }

    return SyncRunSummary(
      pushed: pushed,
      pulled: pulled,
      conflicts: conflicts,
      remaining: await database.syncOutboxCount(),
      cursor: cursor,
    );
  }

  Future<bool> _applyAndPersistRemote({
    required String entityType,
    required String recordId,
    required String action,
    required Map<String, Object?>? payload,
    required int version,
    required String userId,
  }) async {
    final shouldApply = await database.applyRemoteSyncRecord(
      entityType: entityType,
      recordId: recordId,
      action: action,
      payload: payload,
      serverVersion: version,
    );
    if (shouldApply && (entityType == 'favorite' || entityType == 'tasbih_state')) {
      await applyRemote(
        entityType: entityType,
        recordId: recordId,
        action: action,
        payload: payload,
      );
    }
    // The database method records the server version and clears any stale local
    // operation for the same record. The cursor is committed only afterwards.
    if (userId.isEmpty) throw StateError('Missing authenticated user ID.');
    return shouldApply;
  }
}
