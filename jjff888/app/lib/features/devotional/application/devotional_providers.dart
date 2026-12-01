import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';

/// A record type gives Riverpod stable structural equality for query keys.
typedef DevotionalQuery = ({
  String contentType,
  String query,
  String? categoryKey,
  String? occasionKey,
  int? weekdayIndex,
});

final devotionalEntriesProvider =
    FutureProvider.family<List<StoredContentEntry>, DevotionalQuery>((ref, filter) async {
  final database = await ref.watch(khazaenDatabaseProvider.future);
  return database.searchApprovedDevotionalContent(
    contentType: filter.contentType,
    query: filter.query,
    categoryKey: filter.categoryKey,
    occasionKey: filter.occasionKey,
    weekdayIndex: filter.weekdayIndex,
  );
});
