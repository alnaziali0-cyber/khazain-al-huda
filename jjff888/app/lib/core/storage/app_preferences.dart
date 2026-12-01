import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Small key-value abstraction. Use it for user preferences and lightweight
/// state only; Quran/library content and other critical datasets need a real DB.
abstract interface class AppPreferences {
  Future<String?> getString(String key);
  Future<List<String>?> getStringList(String key);
  Future<int?> getInt(String key);
  Future<void> setString(String key, String value);
  Future<void> setStringList(String key, List<String> value);
  Future<void> setInt(String key, int value);
  Future<void> remove(String key);
}

class SharedAppPreferences implements AppPreferences {
  SharedAppPreferences([SharedPreferencesAsync? instance])
      : _instance = instance ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _instance;

  @override
  Future<String?> getString(String key) => _instance.getString(key);

  @override
  Future<List<String>?> getStringList(String key) => _instance.getStringList(key);

  @override
  Future<int?> getInt(String key) => _instance.getInt(key);

  @override
  Future<void> setString(String key, String value) => _instance.setString(key, value);

  @override
  Future<void> setStringList(String key, List<String> value) =>
      _instance.setStringList(key, value);

  @override
  Future<void> setInt(String key, int value) => _instance.setInt(key, value);

  @override
  Future<void> remove(String key) => _instance.remove(key);
}

final appPreferencesProvider = Provider<AppPreferences>((ref) {
  throw StateError('AppPreferences must be initialized in main()');
});
