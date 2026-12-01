import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../prayer/application/prayer_settings_controller.dart';
import '../../prayer/application/prayer_times_service.dart';
import '../../prayer/application/device_time_zone_service.dart';
import '../application/hijri_date_service.dart';

class HijriCalendarPage extends ConsumerWidget {
  const HijriCalendarPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(prayerAppSettingsProvider);
    final calendarDate = settings.timeZoneId != null &&
            DeviceTimeZoneService.isValidIanaTimeZone(settings.timeZoneId!)
        ? const PrayerTimesService().todayInTimeZone(settings.timeZoneId!)
        : DateTime.now();
    final hijriDate = const HijriDateService().fromGregorian(
      calendarDate,
      dayAdjustment: settings.hijriDayAdjustment,
    );
    final controller = ref.read(prayerAppSettingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('التقويم الهجري')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.navyDeep, AppColors.navy, AppColors.navySoft],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(26),
            ),
            child: Column(
              children: [
                const Icon(AppIcons.calendar, color: AppColors.goldSoft, size: 34),
                const SizedBox(height: 14),
                const Text('التاريخ الهجري اليوم', style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 8),
                Text(
                  hijriDate.formatted,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 25, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'التصحيح اليدوي: ${settings.hijriDayAdjustment > 0 ? '+' : ''}${settings.hijriDayAdjustment} يوم',
                  style: const TextStyle(color: AppColors.goldSoft),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('تصحيح بداية الشهر', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(
                    'يمكن تعديل التاريخ بمقدار يومين قبل أو بعد الحساب ليتوافق مع إعلان الجهة الشرعية المعتمدة لديك.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      IconButton.filledTonal(
                        onPressed: settings.hijriDayAdjustment <= -2
                            ? null
                            : () => controller.setHijriDayAdjustment(settings.hijriDayAdjustment - 1),
                        icon: const Icon(Icons.remove),
                      ),
                      Expanded(
                        child: Text(
                          settings.hijriDayAdjustment == 0
                              ? 'دون تعديل'
                              : '${settings.hijriDayAdjustment > 0 ? '+' : ''}${settings.hijriDayAdjustment} يوم',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      IconButton.filledTonal(
                        onPressed: settings.hijriDayAdjustment >= 2
                            ? null
                            : () => controller.setHijriDayAdjustment(settings.hijriDayAdjustment + 1),
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: settings.hijriDayAdjustment == 0
                          ? null
                          : () => controller.setHijriDayAdjustment(0),
                      child: const Text('إعادة الضبط'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(AppIcons.info, color: AppColors.gold),
              title: const Text('حول طريقة عرض التاريخ'),
              subtitle: const Text(
                'يعتمد العرض على التقويم الهجري الحسابي المدني، وليس رصداً للهلال أو تقويماً رسمياً لمرجع ديني. قد يختلف التاريخ المحلي يوماً أو يومين. راجع الإعلان الشرعي وعدّل اليوم يدوياً.',
              ),
              isThreeLine: true,
            ),
          ),
        ],
      ),
    );
  }
}
