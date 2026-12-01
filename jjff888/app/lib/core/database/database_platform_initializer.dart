import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

/// Configures the sqflite implementation once for the current target.
/// Web support uses SQLite/WASM in browser storage and needs the documented
/// one-time `sqflite_common_ffi_web:setup` build step.
abstract final class DatabasePlatformInitializer {
  static Future<void>? _configuration;

  static Future<void> configure() async {
    try {
      await (_configuration ??= _configureOnce());
    } catch (_) {
      _configuration = null;
      rethrow;
    }
  }

  static Future<void> _configureOnce() async {
    if (kIsWeb) {
      databaseFactory = databaseFactoryFfiWeb;
      return;
    }

    final platform = defaultTargetPlatform;
    if (platform == TargetPlatform.windows ||
        platform == TargetPlatform.linux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      final supportDirectory = await getApplicationSupportDirectory();
      await databaseFactory.setDatabasesPath(
        p.join(supportDirectory.path, 'databases'),
      );
    }
    // Android, iOS and macOS use the sqflite plugin's native factory.
  }
}
