import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'sync_api_client.dart';

final syncApiClientProvider = Provider<SyncApiClient>((ref) {
  return SyncApiClient();
});
