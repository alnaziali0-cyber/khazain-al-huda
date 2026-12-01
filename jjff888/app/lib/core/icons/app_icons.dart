import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

/// Single source of truth for the app's Google Material Symbols icon system.
/// Feature screens should use these semantic names rather than arbitrary glyphs.
abstract final class AppIcons {
  static const home = Symbols.home_rounded;
  static const quran = Symbols.menu_book_rounded;
  static const sections = Symbols.grid_view_rounded;
  static const favorites = Symbols.bookmark_rounded;
  static const settings = Symbols.settings_rounded;
  static const duas = Symbols.volunteer_activism_rounded;
  static const ziyarat = Symbols.mosque_rounded;
  static const mosque = Symbols.mosque_rounded;
  static const library = Symbols.library_books_rounded;
  static const audio = Symbols.headphones_rounded;
  static const wallpaper = Symbols.photo_library_rounded;
  static const prayer = Symbols.schedule_rounded;
  static const qibla = Symbols.explore_rounded;
  static const calendar = Symbols.calendar_month_rounded;
  static const search = Symbols.search_rounded;
  static const support = Symbols.support_agent_rounded;
  static const notifications = Symbols.notifications_rounded;
  static const customize = Symbols.tune_rounded;
  static const arrowBack = Symbols.arrow_forward_rounded;
  static const chevron = Symbols.chevron_left_rounded;
  static const location = Symbols.location_on_rounded;
  static const sun = Symbols.wb_sunny_rounded;
  static const moon = Symbols.dark_mode_rounded;
  static const theme = Symbols.contrast_rounded;
  static const language = Symbols.language_rounded;
  static const history = Symbols.history_rounded;
  static const bookmark = Symbols.bookmark_add_rounded;
  static const download = Symbols.download_rounded;
  static const play = Symbols.play_arrow_rounded;
  static const pause = Symbols.pause_rounded;
  static const info = Symbols.info_rounded;
  static const verified = Symbols.verified_rounded;
  static const offline = Symbols.cloud_off_rounded;
  static const menu = Symbols.menu_rounded;
  static const close = Symbols.close_rounded;
  static const add = Symbols.add_rounded;
  static const refresh = Symbols.refresh_rounded;
  static const touch = Symbols.touch_app_rounded;
  static const more = Symbols.more_horiz_rounded;
  static const favorite = Symbols.favorite_rounded;
  static const copy = Symbols.content_copy_rounded;
  static const share = Symbols.share_rounded;
  static const font = Symbols.format_size_rounded;
  static const display = Symbols.display_settings_rounded;
  static const notificationsActive = Symbols.notifications_active_rounded;
  static const compass = Symbols.explore_rounded;
  static const book = Symbols.auto_stories_rounded;
  static const dateRange = Symbols.date_range_rounded;
  static const edit = Symbols.edit_rounded;
  static const shield = Symbols.shield_rounded;
  static const check = Symbols.check_circle_rounded;
  static const lock = Symbols.lock_rounded;
  static const cloud = Symbols.cloud_done_rounded;

  static const catalog = <AppIconSpec>[
    AppIconSpec('الرئيسية', 'التنقل', home),
    AppIconSpec('القرآن الكريم', 'العبادة والمعرفة', quran),
    AppIconSpec('الأقسام', 'التنقل', sections),
    AppIconSpec('المفضلة', 'التنقل', favorites),
    AppIconSpec('الإعدادات', 'التنقل', settings),
    AppIconSpec('الأدعية والمناجاة', 'العبادة والمعرفة', duas),
    AppIconSpec('الزيارات والمراقد', 'العبادة والمعرفة', ziyarat),
    AppIconSpec('المسجد', 'العبادة والمعرفة', mosque),
    AppIconSpec('المكتبة', 'العبادة والمعرفة', library),
    AppIconSpec('الصوتيات', 'العبادة والمعرفة', audio),
    AppIconSpec('الخلفيات', 'أدوات عامة', wallpaper),
    AppIconSpec('مواقيت الصلاة', 'العبادة والمعرفة', prayer),
    AppIconSpec('القبلة', 'العبادة والمعرفة', qibla),
    AppIconSpec('التقويم', 'العبادة والمعرفة', calendar),
    AppIconSpec('الكتاب', 'العبادة والمعرفة', book),
    AppIconSpec('التاريخ', 'العبادة والمعرفة', dateRange),
    AppIconSpec('البحث', 'أدوات عامة', search),
    AppIconSpec('الدعم', 'أدوات عامة', support),
    AppIconSpec('التنبيهات', 'أدوات عامة', notifications),
    AppIconSpec('التخصيص', 'أدوات عامة', customize),
    AppIconSpec('الموقع', 'أدوات عامة', location),
    AppIconSpec('النهار', 'أدوات عامة', sun),
    AppIconSpec('الوضع الليلي', 'أدوات عامة', moon),
    AppIconSpec('المظهر', 'أدوات عامة', theme),
    AppIconSpec('اللغة', 'أدوات عامة', language),
    AppIconSpec('السجل', 'أدوات عامة', history),
    AppIconSpec('إضافة علامة', 'أدوات عامة', bookmark),
    AppIconSpec('التنزيل', 'الصوت والملفات', download),
    AppIconSpec('تشغيل', 'الصوت والملفات', play),
    AppIconSpec('إيقاف مؤقت', 'الصوت والملفات', pause),
    AppIconSpec('مشاركة', 'أدوات عامة', share),
    AppIconSpec('نسخ', 'أدوات عامة', copy),
    AppIconSpec('المعلومات', 'أدوات عامة', info),
    AppIconSpec('موثّق', 'الحالة والأمان', verified),
    AppIconSpec('دون إنترنت', 'الحالة والأمان', offline),
    AppIconSpec('الحماية', 'الحالة والأمان', shield),
    AppIconSpec('تم بنجاح', 'الحالة والأمان', check),
    AppIconSpec('قفل', 'الحالة والأمان', lock),
    AppIconSpec('مزامنة سحابية', 'الحالة والأمان', cloud),
    AppIconSpec('حجم الخط', 'أدوات عامة', font),
    AppIconSpec('إعدادات العرض', 'أدوات عامة', display),
    AppIconSpec('تنبيه فعّال', 'أدوات عامة', notificationsActive),
    AppIconSpec('البوصلة', 'العبادة والمعرفة', compass),
    AppIconSpec('تعديل', 'أدوات عامة', edit),
    AppIconSpec('القائمة', 'التنقل', menu),
    AppIconSpec('إغلاق', 'التنقل', close),
    AppIconSpec('المزيد', 'التنقل', more),
    AppIconSpec('محفوظ ومفضل', 'أدوات عامة', favorite),
    AppIconSpec('عودة', 'التنقل', arrowBack),
    AppIconSpec('انتقال', 'التنقل', chevron),
    AppIconSpec('إضافة', 'أدوات عامة', add),
    AppIconSpec('تحديث', 'أدوات عامة', refresh),
    AppIconSpec('التسبيح', 'العبادة والمعرفة', touch),
  ];
}

class AppIconSpec {
  const AppIconSpec(this.label, this.category, this.icon);

  final String label;
  final String category;
  final IconData icon;
}
