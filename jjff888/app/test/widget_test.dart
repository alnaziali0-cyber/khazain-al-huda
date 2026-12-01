import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:khazaen_al_huda/app/app.dart';
import 'package:khazaen_al_huda/core/providers/theme_provider.dart';
import 'package:khazaen_al_huda/core/storage/app_preferences.dart';
import 'package:khazaen_al_huda/core/content/source_reference.dart';
import 'package:khazaen_al_huda/features/favorites/application/favorites_controller.dart';
import 'package:khazaen_al_huda/features/favorites/domain/favorite_item.dart';
import 'package:khazaen_al_huda/features/tasbih/application/tasbih_controller.dart';

class MemoryPreferences implements AppPreferences {
  final Map<String, Object> values = {};

  @override
  Future<String?> getString(String key) async => values[key] as String?;

  @override
  Future<List<String>?> getStringList(String key) async {
    final value = values[key];
    return value is List<String> ? List<String>.from(value) : null;
  }

  @override
  Future<int?> getInt(String key) async => values[key] as int?;

  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> setStringList(String key, List<String> value) async {
    values[key] = List<String>.from(value);
  }

  @override
  Future<void> setInt(String key, int value) async {
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
  });

  testWidgets('app opens on the Arabic home screen', (tester) async {
    final preferences = MemoryPreferences();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appPreferencesProvider.overrideWithValue(preferences),
          initialThemeModeProvider.overrideWithValue(ThemeMode.system),
          initialFavoritesProvider.overrideWithValue(const <FavoriteItem>[]),
          initialTasbihCountProvider.overrideWithValue(0),
        ],
        child: const KhazaenApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('خزائن الهدى'), findsWidgets);
    expect(find.text('الوصول السريع'), findsOneWidget);
    expect(find.text('القرآن الكريم'), findsWidgets);
  });

  test('favorites are persisted and duplicate IDs are ignored', () async {
    final preferences = MemoryPreferences();
    final controller = FavoritesController(preferences, const []);
    const item = FavoriteItem(
      id: 'test_item',
      title: 'عنصر تجريبي',
      category: 'اختبار',
      route: '/sections',
    );

    await controller.save(item);
    await controller.save(item);

    expect(controller.state, hasLength(1));
    expect(preferences.values['khazaen.favorites.v1'], hasLength(1));
    await controller.remove(item.id);
    expect(controller.state, isEmpty);
    expect(preferences.values['khazaen.favorites.v1'], isEmpty);
  });

  test('tasbih count increments and reset persists', () async {
    final preferences = MemoryPreferences();
    final controller = TasbihController(preferences, 4);

    await controller.increment();
    expect(controller.state, 5);
    expect(preferences.values['khazaen.tasbih.count'], 5);

    await controller.reset();
    expect(controller.state, 0);
    expect(preferences.values['khazaen.tasbih.count'], 0);
  });

  test('theme preference persists as a stable enum name', () async {
    final preferences = MemoryPreferences();
    final controller = ThemeModeController(preferences, ThemeMode.system);

    await controller.setMode(ThemeMode.dark);

    expect(controller.state, ThemeMode.dark);
    expect(preferences.values['khazaen.theme_mode'], 'dark');
    expect(themeModeFromStorage('light'), ThemeMode.light);
    expect(themeModeFromStorage('unknown'), ThemeMode.system);
  });


  test('religious content requires attribution and rights metadata', () {
    const incomplete = SourceReference(
      sourceTitle: 'كتاب',
      author: '',
      edition: 'طبعة محددة',
      rightsStatement: 'غير محدد',
    );
    const complete = SourceReference(
      sourceTitle: 'كتاب موثق',
      author: 'مؤلف موثق',
      edition: 'الطبعة الأولى',
      rightsStatement: 'نص متاح وفق ترخيص مذكور',
      publisher: 'الناشر',
      volume: 1,
      page: 10,
    );

    expect(incomplete.isPublishable, isFalse);
    expect(complete.isPublishable, isTrue);
  });

}