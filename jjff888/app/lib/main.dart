import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;

import 'app/app.dart';
import 'core/providers/theme_provider.dart';
import 'core/storage/app_preferences.dart';
import 'features/favorites/application/favorites_controller.dart';
import 'features/favorites/domain/favorite_item.dart';
import 'features/tasbih/application/tasbih_controller.dart';
import 'features/prayer/domain/prayer_app_settings.dart';
import 'features/prayer/application/prayer_settings_controller.dart';
import 'features/prayer/application/device_time_zone_service.dart';
import 'features/audio/application/audio_providers.dart';
import 'features/audio/application/khazaen_audio_handler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('ar');
  timezone_data.initializeTimeZones();

  final preferences = SharedAppPreferences();
  String? storedTheme;
  List<String>? storedFavorites;
  var storedTasbihCount = 0;
  String? storedPrayerSettings;
  try {
    storedTheme = await preferences.getString('khazaen.theme_mode');
    storedFavorites = await preferences.getStringList('khazaen.favorites.v1');
    storedTasbihCount = await preferences.getInt('khazaen.tasbih.count') ?? 0;
    storedPrayerSettings = await preferences.getString(prayerSettingsStorageKey);
  } catch (_) {
    // Keep the app usable with safe defaults if the platform store is unavailable.
  }

  final decodedPrayerSettings = PrayerAppSettings.decode(storedPrayerSettings);
  final detectedTimeZone = await const DeviceTimeZoneService().getDeviceTimeZoneId();
  final savedZoneIsValid = decodedPrayerSettings.timeZoneId == null ||
      DeviceTimeZoneService.isValidIanaTimeZone(decodedPrayerSettings.timeZoneId!);
  final sanitizedPrayerSettings = savedZoneIsValid
      ? decodedPrayerSettings
      : decodedPrayerSettings.copyWith(clearTimeZone: true);
  final initialPrayerSettings = sanitizedPrayerSettings.timeZoneId == null && detectedTimeZone != null
      ? sanitizedPrayerSettings.copyWith(timeZoneId: detectedTimeZone)
      : sanitizedPrayerSettings;

  // Keep one application-wide player so playback can continue while navigating.
  // Adds the media_kit backend for Windows/Linux desktop targets.
  JustAudioMediaKit.ensureInitialized();
  final audioHandler = await KhazaenAudioHandler.initialize();

  runApp(
    ProviderScope(
      overrides: [
        appPreferencesProvider.overrideWithValue(preferences),
        initialThemeModeProvider.overrideWithValue(themeModeFromStorage(storedTheme)),
        initialFavoritesProvider.overrideWithValue(
          FavoriteItem.decodeMany(storedFavorites ?? const []),
        ),
        initialTasbihCountProvider.overrideWithValue(storedTasbihCount),
        initialPrayerAppSettingsProvider.overrideWithValue(initialPrayerSettings),
        audioHandlerProvider.overrideWithValue(audioHandler),
      ],
      child: const KhazaenApp(),
    ),
  );
}
