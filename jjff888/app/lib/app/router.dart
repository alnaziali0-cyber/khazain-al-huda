import 'package:go_router/go_router.dart';

import '../features/audio/presentation/audio_page.dart';
import '../features/audio/presentation/audio_player_page.dart';
import '../features/audio/presentation/audio_import_page.dart';
import '../features/audio/presentation/audio_review_page.dart';
import '../features/audio/presentation/audio_downloads_page.dart';
import '../features/account_sync/presentation/account_sync_page.dart';
import '../features/admin/presentation/admin_console_page.dart';
import '../features/diagnostics/presentation/diagnostics_page.dart';
import '../features/duas/presentation/duas_page.dart';
import '../features/favorites/presentation/favorites_page.dart';
import '../features/home/presentation/home_page.dart';
import '../features/wallpapers/presentation/wallpapers_page.dart';
import '../features/library/presentation/library_page.dart';
import '../features/library/presentation/library_book_page.dart';
import '../features/library/presentation/library_chapter_page.dart';
import '../features/library/presentation/library_import_page.dart';
import '../features/library/presentation/library_review_page.dart';
import '../features/library/presentation/content_reader_page.dart';
import '../features/content_import/presentation/content_import_page.dart';
import '../features/content_delivery/presentation/content_updates_page.dart';
import '../features/prayer/presentation/prayer_page.dart';
import '../features/hijri/presentation/hijri_calendar_page.dart';
import '../features/qibla/presentation/qibla_page.dart';
import '../features/quran/presentation/quran_page.dart';
import '../features/quran/presentation/quran_reader_page.dart';
import '../features/content_review/presentation/content_review_page.dart';
import '../features/sections/presentation/sections_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/settings/presentation/icon_catalog_page.dart';
import '../features/ziyarat/presentation/ziyarat_page.dart';
import '../features/tasbih/presentation/tasbih_page.dart';
import '../shared/navigation/app_shell.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    ShellRoute(
      builder: (context, state, child) => AppShell(child: child, location: state.uri.path),
      routes: [
        GoRoute(path: '/', builder: (context, state) => const HomePage()),
        GoRoute(path: '/quran', builder: (context, state) => const QuranPage()),
        GoRoute(path: '/sections', builder: (context, state) => const SectionsPage()),
        GoRoute(path: '/favorites', builder: (context, state) => const FavoritesPage()),
        GoRoute(path: '/audio', builder: (context, state) => const AudioPage()),
        GoRoute(path: '/wallpapers', builder: (context, state) => const WallpapersPage()),
        GoRoute(path: '/settings', builder: (context, state) => const SettingsPage()),
        GoRoute(path: '/content-updates', builder: (context, state) => const ContentUpdatesPage()),
      ],
    ),
    GoRoute(path: '/prayer', builder: (context, state) => const PrayerPage()),
    GoRoute(path: '/hijri', builder: (context, state) => const HijriCalendarPage()),
    GoRoute(path: '/qibla', builder: (context, state) => const QiblaPage()),
    GoRoute(path: '/library', builder: (context, state) => const LibraryPage()),
    GoRoute(path: '/library/import', builder: (context, state) => const LibraryImportPage()),
    GoRoute(path: '/library/review', builder: (context, state) => const LibraryReviewPage()),
    GoRoute(
      path: '/library/book',
      builder: (context, state) => LibraryBookPage(
        bookId: state.uri.queryParameters['bookId'] ?? '',
      ),
    ),
    GoRoute(
      path: '/library/chapter',
      builder: (context, state) => LibraryChapterPage(
        bookId: state.uri.queryParameters['bookId'] ?? '',
        chapterId: state.uri.queryParameters['chapterId'] ?? '',
      ),
    ),
    GoRoute(path: '/content-import', builder: (context, state) => const ContentImportPage()),
    GoRoute(
      path: '/content-review',
      builder: (context, state) => const ContentReviewPage(),
    ),
    GoRoute(
      path: '/quran/reader',
      builder: (context, state) => QuranReaderPage(
        contentId: state.uri.queryParameters['id'] ?? '',
        initialAyah: int.tryParse(state.uri.queryParameters['ayah'] ?? ''),
      ),
    ),
    GoRoute(
      path: '/content',
      builder: (context, state) => ContentReaderPage(
        contentId: state.uri.queryParameters['id'] ?? '',
      ),
    ),
    GoRoute(path: '/duas', builder: (context, state) => const DuasPage()),
    GoRoute(path: '/ziyarat', builder: (context, state) => const ZiyaratPage()),
    GoRoute(path: '/audio/player', builder: (context, state) => const AudioPlayerPage()),
    GoRoute(path: '/audio/import', builder: (context, state) => const AudioImportPage()),
    GoRoute(path: '/audio/review', builder: (context, state) => const AudioReviewPage()),
    GoRoute(path: '/audio/downloads', builder: (context, state) => const AudioDownloadsPage()),
    GoRoute(path: '/icon-catalog', builder: (context, state) => const IconCatalogPage()),
    GoRoute(path: '/tasbih', builder: (context, state) => const TasbihPage()),
    GoRoute(path: '/account-sync', builder: (context, state) => const AccountSyncPage()),
    GoRoute(path: '/admin-console', builder: (context, state) => const AdminConsolePage()),
    GoRoute(path: '/diagnostics', builder: (context, state) => const DiagnosticsPage()),
  ],
);
