import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../hijri/application/hijri_date_service.dart';
import '../../prayer/application/device_time_zone_service.dart';
import '../../prayer/application/prayer_settings_controller.dart';
import '../../prayer/application/prayer_times_service.dart';
import '../../prayer/domain/prayer_app_settings.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  Timer? _minuteRefresh;

  @override
  void initState() {
    super.initState();
    _minuteRefresh = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _minuteRefresh?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(prayerAppSettingsProvider);
    final zone = settings.timeZoneId;
    var calendarDate = DateTime.now();
    if (zone != null && DeviceTimeZoneService.isValidIanaTimeZone(zone)) {
      calendarDate = const PrayerTimesService().todayInTimeZone(zone);
    }
    final hijriToday = const HijriDateService().fromGregorian(
      calendarDate,
      dayAdjustment: settings.hijriDayAdjustment,
    ).formatted;
    final nextPrayer = _nextPrayer(settings);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      drawer: _HomeDrawer(),
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 12),
                child: Row(
                  children: [
                    Builder(
                      builder: (context) => IconButton(
                        tooltip: 'القائمة',
                        onPressed: () => Scaffold.of(context).openDrawer(),
                        icon: const Icon(AppIcons.menu),
                      ),
                    ),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => context.push('/hijri'),
                        child: Column(
                          children: [
                            Text(
                              hijriToday,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'التقويم الهجري',
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'الدعم الفني',
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (dialogContext) => AlertDialog(
                          title: const Text('الدعم الفني'),
                          content: const Text(
                            'قناة التواصل الرسمية غير مضافة إلى ملفات هذا الإصدار. يمكن استخدام صفحة التشخيص لنسخ تقرير تقني آمن عند الإبلاغ عن مشكلة.',
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(dialogContext),
                              child: const Text('إغلاق'),
                            ),
                            FilledButton.tonal(
                              onPressed: () {
                                Navigator.pop(dialogContext);
                                context.push('/diagnostics');
                              },
                              child: const Text('التشخيص'),
                            ),
                          ],
                        ),
                      ),
                      icon: const Icon(AppIcons.support),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 28),
              sliver: SliverList.list(
                children: [
                  _PrayerHighlight(
                    locationLabel: settings.locationLabel,
                    nextPrayer: nextPrayer,
                    onTap: () => context.push('/prayer'),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isDark
                            ? const [Color(0xFF1E3828), Color(0xFF121F17)]
                            : const [AppColors.navy, AppColors.navySoft],
                        begin: AlignmentDirectional.topStart,
                        end: AlignmentDirectional.bottomEnd,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Stack(
                      children: [
                        PositionedDirectional(
                          end: -18,
                          top: -18,
                          child: Icon(
                            AppIcons.mosque,
                            size: 132,
                            color: Colors.white.withValues(alpha: 0.06),
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'خزائن الهدى',
                              style: TextStyle(
                              color: AppColors.goldSoft,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'مساحةٌ للذكر والمعرفة',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 23,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'اجعل القرآن والدعاء والقراءة جزءاً من يومك.',
                              style: TextStyle(
                                color: Colors.white70,
                                height: 1.6,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 16),
                            OutlinedButton.icon(
                              onPressed: () => context.go('/quran'),
                              icon: const Icon(AppIcons.quran, size: 18),
                              label: const Text('افتح المصحف'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: AppColors.goldSoft),
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  _SectionHeading(
                    title: 'الوصول السريع',
                    action: 'كل الأقسام',
                    onAction: () => context.go('/sections'),
                  ),
                  const SizedBox(height: 10),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.55,
                    children: [
                      _QuickTile(
                        title: 'القرآن الكريم',
                        subtitle: 'قراءة وتدبر',
                        icon: AppIcons.quran,
                        onTap: () => context.go('/quran'),
                      ),
                      _QuickTile(
                        title: 'الأدعية',
                        subtitle: 'ذكر ومناجاة',
                        icon: AppIcons.duas,
                        onTap: () => context.push('/duas'),
                      ),
                      _QuickTile(
                        title: 'الزيارات',
                        subtitle: 'نصوص موثقة',
                        icon: AppIcons.ziyarat,
                        onTap: () => context.push('/ziyarat'),
                      ),
                      _QuickTile(
                        title: 'القبلة',
                        subtitle: 'اتجاه القبلة',
                        icon: AppIcons.qibla,
                        onTap: () => context.push('/qibla'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  _SectionHeading(
                    title: 'مكتبة خزائن الهدى',
                    action: 'عرض الكل',
                    onAction: () => context.push('/library'),
                  ),
                  const SizedBox(height: 9),
                  _FeatureRow(
                    title: 'المكتبة الإسلامية',
                    subtitle: 'كتب ومراجع مع بيانات المصدر والطبعة',
                    icon: AppIcons.library,
                    onTap: () => context.push('/library'),
                  ),
                  const SizedBox(height: 8),
                  _FeatureRow(
                    title: 'الصوتيات',
                    subtitle: 'تلاوات وأدعية ومسموعات معتمدة',
                    icon: AppIcons.audio,
                    onTap: () => context.go('/audio'),
                  ),
                  const SizedBox(height: 8),
                  _FeatureRow(
                    title: 'المسبحة الإلكترونية',
                    subtitle: 'عداد تسبيح مع حفظ تلقائي',
                    icon: AppIcons.touch,
                    onTap: () => context.push('/tasbih'),
                  ),
                  const SizedBox(height: 22),
                  _SectionHeading(
                    title: 'خلفيات إسلامية',
                    action: 'عرض الكل',
                    onAction: () => context.go('/wallpapers'),
                  ),
                  const SizedBox(height: 10),
                  const _WallpaperPreviewStrip(),
                  const SizedBox(height: 18),
                  Center(
                    child: Text(
                      'خزائن الهدى • رفيقك للعبادة والمعرفة',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  PrayerTimeItem? _nextPrayer(PrayerAppSettings settings) {
    final latitude = settings.latitude;
    final longitude = settings.longitude;
    final timeZoneId = settings.timeZoneId;
    if (latitude == null || longitude == null || timeZoneId == null ||
        !DeviceTimeZoneService.isValidIanaTimeZone(timeZoneId)) {
      return null;
    }
    try {
      final service = const PrayerTimesService();
      final now = service.todayInTimeZone(timeZoneId);
      final today = service.calculate(
        latitude: latitude,
        longitude: longitude,
        date: now,
        timeZoneId: timeZoneId,
        settings: settings,
      );
      final current = today.nextPrayerAt(now);
      if (current != null) return current;
      final tomorrow = now.add(const Duration(days: 1));
      final nextDay = service.calculate(
        latitude: latitude,
        longitude: longitude,
        date: tomorrow,
        timeZoneId: timeZoneId,
        settings: settings,
      );
      return nextDay.items.firstWhere((item) => item.isPrayer);
    } on Object {
      return null;
    }
  }
}

class _PrayerHighlight extends StatelessWidget {
  const _PrayerHighlight({
    required this.locationLabel,
    required this.nextPrayer,
    required this.onTap,
  });

  final String? locationLabel;
  final PrayerTimeItem? nextPrayer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final prayer = nextPrayer;
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(AppIcons.prayer, color: AppColors.gold, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('الصلاة القادمة', style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 3),
                    Text(
                      prayer == null ? 'اضبط موقعك لعرض المواقيت' : prayer.label,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      locationLabel == null || locationLabel!.isEmpty
                          ? 'الموقع غير محدد'
                          : locationLabel!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              if (prayer != null)
                Text(
                  '${prayer.time.hour.toString().padLeft(2, '0')}:${prayer.time.minute.toString().padLeft(2, '0')}',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                )
              else
                const Icon(AppIcons.chevron, color: AppColors.gold),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.action, required this.onAction});
  final String title;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
          TextButton(onPressed: onAction, child: Text(action)),
        ],
      );
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.gold.withValues(alpha: 0.14)
                      : AppColors.navy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(icon, color: Theme.of(context).colorScheme.primary, size: 22),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 12),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.gold.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: Theme.of(context).colorScheme.primary),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          subtitle: Text(subtitle, style: const TextStyle(fontSize: 11)),
          trailing: const Icon(AppIcons.chevron, size: 20),
        ),
      );
}

class _HomeDrawer extends StatelessWidget {
  const _HomeDrawer();

  @override
  Widget build(BuildContext context) => Drawer(
        child: SafeArea(
          child: ListView(
            padding: EdgeInsets.zero,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                child: Row(
                  children: [
                    Image.asset(
                      'assets/brand/khazaen_logo.png',
                      width: 52,
                      height: 52,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('خزائن الهدى', style: Theme.of(context).textTheme.titleLarge),
                        Text('رفيقك للعبادة والمعرفة', style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(),
              _DrawerItem(icon: AppIcons.home, title: 'الرئيسية', route: '/'),
              _DrawerItem(icon: AppIcons.quran, title: 'القرآن الكريم', route: '/quran'),
              _DrawerItem(icon: AppIcons.duas, title: 'الأدعية والمناجاة', route: '/duas'),
              _DrawerItem(icon: AppIcons.ziyarat, title: 'الزيارات', route: '/ziyarat'),
              _DrawerItem(icon: AppIcons.library, title: 'المكتبة الإسلامية', route: '/library'),
              _DrawerItem(icon: AppIcons.audio, title: 'الصوتيات', route: '/audio'),
              _DrawerItem(icon: AppIcons.prayer, title: 'مواقيت الصلاة', route: '/prayer'),
              _DrawerItem(icon: AppIcons.qibla, title: 'القبلة', route: '/qibla'),
              _DrawerItem(icon: AppIcons.touch, title: 'المسبحة', route: '/tasbih'),
              _DrawerItem(icon: AppIcons.calendar, title: 'التقويم الهجري', route: '/hijri'),
              _DrawerItem(icon: AppIcons.favorites, title: 'المفضلة', route: '/favorites'),
              _DrawerItem(icon: AppIcons.settings, title: 'الإعدادات', route: '/settings'),
            ],
          ),
        ),
      );
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({required this.icon, required this.title, required this.route});
  final IconData icon;
  final String title;
  final String route;

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon),
        title: Text(title),
        trailing: const Icon(AppIcons.chevron, size: 18),
        onTap: () {
          Navigator.of(context).pop();
          context.go(route);
        },
      );
}

class _WallpaperPreviewStrip extends StatelessWidget {
  const _WallpaperPreviewStrip();

  static const _items = <({String title, String url})>[
    (title: 'قبة الروضة', url: 'https://lh3.googleusercontent.com/aida/ALJJyrDhpdgHV0MqIav6E9SeutOiLI-a-HIqJt5Q0XeFQwNJlpS5ZvkPTXp3yz1EnVyE9yq0SosP6Pae0c_2WglgZHorVNuCktcgSLlZdpn_Kqprfpaf8DnM4ecrnL9NMqAewOswQEtj_y9w7QG57_pYK9s_M8430dCSxF_gGLtCulZBLnUGIo7LFr8ebtrcgZaec1aAPR5Eq4ekH571rg4Nq6StXHW_6S40kuEkCAeXvHO8bF6MvWjE-0w'),
    (title: 'فانوس الصحن', url: 'https://lh3.googleusercontent.com/aida/ALJJyrD2dPJ6qEP7vjjc0ttx79RJWI5LW1vS9h0yVg0rigSyQGQLTlQ7KFSUIejhyo-wfwvYzGR3IuaFq07xJh-J_GH9cwbknsxP9hvzHSa26GW_IMCRufpH9kiEPwmNZmB-7_cuDyXHyrYDQB_5wUrM-TGb3b1OywXA-Oyj65miz2_dLGaLeKMumB586hN3D7vrc3tt8O5KgXHisPH8kFwCcrjHwmVu2w4GamuRqW4SmQwUR2iE2KlJqL1X1CbFyK9v6lI'),
    (title: 'هلال الفجر', url: 'https://lh3.googleusercontent.com/aida/ALJJyrC0jb2O_DEcXvenf7ZqRsKVDwwbbk8dOMq3jfEODccsqlBxe_xLN2bq1LmOkoZa1qli1OdJZGlzJSeHKitUXgqA9mPaa8JYwfXD4L2sLJAU5ZSRycEkfXvcbFato4Hq95GBUxS5rCgDOMO2ETo60oZ8uFBo0-QrlwCe7a9eg68c-LWdvdSaNAa8TbJ5SMCw59lvyv3bRDnC44BLE8WeyxoOqEWxC0Q07VV9vUDz8Ly4HK-tqCjSeim31my3K35l2A'),
  ];

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 144,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: _items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, index) {
            final item = _items[index];
            return SizedBox(
              width: 148,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => context.go('/wallpapers'),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        item.url,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: AppColors.navySoft,
                          child: const Icon(AppIcons.wallpaper, color: Colors.white70, size: 34),
                        ),
                      ),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(9),
                          color: Colors.black.withValues(alpha: 0.52),
                          child: Text(item.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      );
}
