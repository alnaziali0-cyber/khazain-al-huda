import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khazaen_al_huda/core/database/database_providers.dart';
import 'package:khazaen_al_huda/core/database/khazaen_database.dart';
import 'package:khazaen_al_huda/core/sync/sync_api_client.dart';
import 'package:khazaen_al_huda/core/sync/sync_providers.dart';
import 'package:khazaen_al_huda/features/diagnostics/presentation/diagnostics_page.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('diagnostics page shows local health without requiring an API', (tester) async {
    final database = await KhazaenDatabase.openAtPath(inMemoryDatabasePath);
    addTearDown(database.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          khazaenDatabaseProvider.overrideWith((ref) async => database),
          syncApiClientProvider.overrideWithValue(SyncApiClient(baseUrl: '')),
        ],
        child: const MaterialApp(home: DiagnosticsPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('تشخيص التطبيق'), findsOneWidget);
    expect(find.text('قاعدة البيانات المحلية'), findsOneWidget);
    expect(find.text('OK'), findsOneWidget);
    expect(find.text('غير مهيّأ'), findsOneWidget);
    expect(find.text('0'), findsWidgets);
  });
}
