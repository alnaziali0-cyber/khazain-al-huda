import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../application/device_location_service.dart';
import '../application/device_time_zone_service.dart';
import '../application/prayer_settings_controller.dart';
import '../application/prayer_times_service.dart';
import '../domain/prayer_app_settings.dart';

class PrayerPage extends ConsumerStatefulWidget {
  const PrayerPage({super.key});

  @override
  ConsumerState<PrayerPage> createState() => _PrayerPageState();
}

class _PrayerPageState extends ConsumerState<PrayerPage> with WidgetsBindingObserver {
  static const _service = PrayerTimesService();
  static const _locationService = DeviceLocationService();
  static const _timeZoneService = DeviceTimeZoneService();
  bool _isLocating = false;
  String? _locationError;
  Timer? _minuteRefreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startMinuteRefresh();
  }

  void _startMinuteRefresh() {
    _minuteRefreshTimer ??= Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  void _stopMinuteRefresh() {
    _minuteRefreshTimer?.cancel();
    _minuteRefreshTimer = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (mounted) setState(() {});
      _startMinuteRefresh();
    } else {
      _stopMinuteRefresh();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopMinuteRefresh();
    super.dispose();
  }

  Future<void> _useDeviceLocation() async {
    setState(() {
      _isLocating = true;
      _locationError = null;
    });
    try {
      final location = await _locationService.getCurrentLocation();
      final timeZoneId = await _timeZoneService.getDeviceTimeZoneId() ??
          ref.read(prayerAppSettingsProvider).timeZoneId;
      if (timeZoneId == null || !DeviceTimeZoneService.isValidIanaTimeZone(timeZoneId)) {
        throw StateError('تعذر اكتشاف المنطقة الزمنية تلقائياً. أدخل معرف IANA يدوياً مثل Asia/Baghdad.');
      }
      await ref.read(prayerAppSettingsProvider.notifier).setLocation(
            latitude: location.latitude,
            longitude: location.longitude,
            label: 'موقعي الحالي',
            timeZoneId: timeZoneId,
          );
    } catch (error) {
      if (mounted) setState(() => _locationError = _friendlyLocationError(error));
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  String _friendlyLocationError(Object error) {
    if (error is LocationServiceDisabledException) {
      return 'خدمة الموقع متوقفة. فعّلها من إعدادات الجهاز ثم أعد المحاولة.';
    }
    if (error is TimeoutException) {
      return 'استغرق تحديد الموقع وقتاً طويلاً. تحقق من GPS والاتصال بالأقمار الصناعية ثم أعد المحاولة.';
    }
    return error.toString().replaceFirst('Exception: ', '');
  }

  Future<void> _showManualLocationDialog(PrayerAppSettings current) async {
    final labelController = TextEditingController(text: current.locationLabel ?? '');
    final latitudeController = TextEditingController(text: current.latitude?.toString() ?? '');
    final longitudeController = TextEditingController(text: current.longitude?.toString() ?? '');
    final detectedTimeZone = await _timeZoneService.getDeviceTimeZoneId();
    if (!mounted) return;
    final timeZoneController = TextEditingController(text: current.timeZoneId ?? detectedTimeZone ?? '');
    final formKey = GlobalKey<FormState>();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('إدخال الموقع يدوياً'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: labelController,
                  decoration: const InputDecoration(labelText: 'اسم الموقع (اختياري)'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: latitudeController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: const InputDecoration(labelText: 'خط العرض Latitude'),
                  validator: (value) => _validateCoordinate(value, -90, 90),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: longitudeController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: const InputDecoration(labelText: 'خط الطول Longitude'),
                  validator: (value) => _validateCoordinate(value, -180, 180),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: timeZoneController,
                  textCapitalization: TextCapitalization.none,
                  decoration: const InputDecoration(
                    labelText: 'المنطقة الزمنية IANA',
                    hintText: 'Asia/Baghdad',
                    helperText: 'مثال: Asia/Baghdad أو Europe/London',
                  ),
                  validator: _validateTimeZone,
                ),
                const SizedBox(height: 8),
                Text(
                  'أدخل إحداثيات الموقع المطلوب بدقة. لا يتم إرسالها إلى خادم.',
                  style: Theme.of(dialogContext).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final latitude = double.parse(latitudeController.text.trim());
              final longitude = double.parse(longitudeController.text.trim());
              try {
                await ref.read(prayerAppSettingsProvider.notifier).setLocation(
                      latitude: latitude,
                      longitude: longitude,
                      label: labelController.text,
                      timeZoneId: timeZoneController.text.trim(),
                    );
                if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              } catch (error) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('تعذر حفظ الموقع: $error')),
                  );
                }
              }
            },
            child: const Text('حفظ الموقع'),
          ),
        ],
      ),
    );
    labelController.dispose();
    latitudeController.dispose();
    longitudeController.dispose();
    timeZoneController.dispose();
  }

  String? _validateCoordinate(String? value, double min, double max) {
    final parsed = double.tryParse(value?.trim() ?? '');
    if (parsed == null || !parsed.isFinite) return 'أدخل رقماً صحيحاً';
    if (parsed < min || parsed > max) return 'القيمة يجب أن تكون بين $min و$max';
    return null;
  }

  String? _validateTimeZone(String? value) {
    final candidate = value?.trim() ?? '';
    if (candidate.isEmpty) return 'أدخل المنطقة الزمنية';
    if (!DeviceTimeZoneService.isValidIanaTimeZone(candidate)) {
      return 'معرف غير صالح. استخدم صيغة مثل Asia/Baghdad';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(prayerAppSettingsProvider);
    final hasCalculationContext = settings.hasLocation &&
        settings.timeZoneId != null &&
        DeviceTimeZoneService.isValidIanaTimeZone(settings.timeZoneId!);
    final today = hasCalculationContext
        ? _service.todayInTimeZone(settings.timeZoneId!)
        : DateTime.now();
    final schedule = hasCalculationContext
        ? _service.calculate(
            latitude: settings.latitude!,
            longitude: settings.longitude!,
            date: today,
            timeZoneId: settings.timeZoneId!,
            settings: settings,
          )
        : null;
    final now = DateTime.now();
    final nextPrayer = schedule?.nextPrayerAt(now);
    final tomorrowFajr = hasCalculationContext && nextPrayer == null
        ? _service.calculate(
            latitude: settings.latitude!,
            longitude: settings.longitude!,
            date: DateTime(today.year, today.month, today.day + 1),
            timeZoneId: settings.timeZoneId!,
            settings: settings,
          ).items.first
        : null;

    return Scaffold(
      appBar: AppBar(title: const Text('مواقيت الصلاة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.navy,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(AppIcons.prayer, color: AppColors.goldSoft, size: 30),
                SizedBox(height: 12),
                Text('مواقيت بحسب الموقع وطريقة الحساب', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 19)),
                SizedBox(height: 7),
                Text('الأوقات ناتجة عن حساب فلكي محلي. راجع إعدادات الجهة الدينية المعتمدة في منطقتك عند الحاجة إلى المطابقة الرسمية.', style: TextStyle(color: Colors.white70, height: 1.5)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(AppIcons.location, color: AppColors.gold),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('الموقع الجغرافي', style: TextStyle(fontWeight: FontWeight.w800)),
                            Text(
                              settings.hasLocation
                                  ? '${settings.locationLabel ?? 'موقع محفوظ'} • ${settings.latitude!.toStringAsFixed(4)}, ${settings.longitude!.toStringAsFixed(4)}\nالمنطقة الزمنية: ${settings.timeZoneId ?? 'غير محددة'}'
                                  : 'لم يتم تحديد موقع بعد',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_locationError != null) ...[
                    const SizedBox(height: 8),
                    Text(_locationError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ],
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _isLocating ? null : _useDeviceLocation,
                    icon: _isLocating
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(AppIcons.location),
                    label: Text(_isLocating ? 'جارٍ تحديد الموقع…' : 'استخدام موقع الجهاز'),
                  ),
                  TextButton.icon(
                    onPressed: () => _showManualLocationDialog(settings),
                    icon: const Icon(AppIcons.edit, size: 18),
                    label: const Text('إدخال الإحداثيات يدوياً'),
                  ),
                  if (settings.hasLocation)
                    TextButton.icon(
                      onPressed: () => ref.read(prayerAppSettingsProvider.notifier).clearLocation(),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('حذف الموقع المحفوظ'),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('طريقة الحساب', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: settings.calculationMethod,
                    decoration: const InputDecoration(isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'jafari', child: Text('الجعفري — معهد ليفا، قم')),
                      DropdownMenuItem(value: 'tehran', child: Text('طهران — معهد الجيوفيزياء')),
                      DropdownMenuItem(value: 'mwl', child: Text('رابطة العالم الإسلامي')),
                      DropdownMenuItem(value: 'karachi', child: Text('كراتشي')),
                      DropdownMenuItem(value: 'ummAlQura', child: Text('أم القرى')),
                      DropdownMenuItem(value: 'egyptian', child: Text('الهيئة المصرية للمساحة')),
                    ],
                    onChanged: (value) {
                      if (value != null) ref.read(prayerAppSettingsProvider.notifier).setCalculationMethod(value);
                    },
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'تختلف المعايير الفلكية بين الجهات. اختيار «الجعفري» يستخدم إعدادات Jafari المعرّفة في مكتبة الحساب؛ ويمكن ضبط فروقات الدقائق أدناه.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ),
          if (schedule != null) ...[
            const SizedBox(height: 12),
            Card(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: ListTile(
                leading: const Icon(AppIcons.notificationsActive),
                title: Text(nextPrayer?.label ?? (tomorrowFajr == null ? 'المواقيت' : 'الفجر غداً')),
                subtitle: Text('التوقيت المحلي للمنطقة: ${settings.timeZoneId}'),
                trailing: Text(
                  DateFormat('HH:mm').format(nextPrayer?.time ?? tomorrowFajr!.time),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: schedule.items.map((item) {
                  final adjustment = settings.prayerAdjustments[item.key] ?? 0;
                  return Column(
                    children: [
                      ListTile(
                        leading: Icon(item.isPrayer ? AppIcons.prayer : AppIcons.sun, color: AppColors.gold),
                        title: Text(item.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: adjustment == 0 ? null : Text('تعديل يدوي: ${adjustment > 0 ? '+' : ''}$adjustment دقيقة'),
                        trailing: Text(DateFormat('HH:mm').format(item.time), style: Theme.of(context).textTheme.titleMedium),
                      ),
                      if (item.key != 'isha') const Divider(height: 1, indent: 16, endIndent: 16),
                    ],
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            _AdjustmentCard(settings: settings),
          ] else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    const Icon(AppIcons.location, size: 36, color: AppColors.gold),
                    const SizedBox(height: 10),
                    Text(settings.hasLocation ? 'أدخل المنطقة الزمنية لحساب مواقيت الموقع' : 'حدد موقعك لاحتساب المواقيت', style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 5),
                    Text(settings.hasLocation
                        ? 'الإحداثيات محفوظة، لكن يلزم معرف منطقة زمنية IANA دقيق. افتح إدخال الموقع وأكمل هذا الحقل.'
                        : 'يمكنك السماح بالوصول إلى الموقع أو إدخال الإحداثيات يدوياً. لن نعرض مواقيت افتراضية.', textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'الحساب الفلكي لا يغني عن مراجعة تقويم الجهة الشرعية التي تتبعها؛ وقد توجد فروقات محلية أو فقهية، خصوصاً في بداية وقت المغرب والفجر.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _AdjustmentCard extends ConsumerWidget {
  const _AdjustmentCard({required this.settings});
  final PrayerAppSettings settings;

  static const _prayers = <(String, String)>[
    ('fajr', 'الفجر'),
    ('sunrise', 'الشروق'),
    ('dhuhr', 'الظهر'),
    ('asr', 'العصر'),
    ('maghrib', 'المغرب'),
    ('isha', 'العشاء'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(prayerAppSettingsProvider.notifier);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('تعديل الدقائق يدوياً', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('النطاق من −30 إلى +30 دقيقة لكل وقت. استخدمه فقط عند توفر مرجع محلي موثوق.', style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            ..._prayers.map((entry) {
              final value = settings.prayerAdjustments[entry.$1] ?? 0;
              return Row(
                children: [
                  Expanded(child: Text(entry.$2)),
                  IconButton(
                    tooltip: 'تقليل دقيقة',
                    onPressed: value <= -30 ? null : () => controller.setPrayerAdjustment(entry.$1, value - 1),
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                  SizedBox(width: 34, child: Text('$value', textAlign: TextAlign.center)),
                  IconButton(
                    tooltip: 'زيادة دقيقة',
                    onPressed: value >= 30 ? null : () => controller.setPrayerAdjustment(entry.$1, value + 1),
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              );
            }),
          ],
        ),
      ),
    );
  }
}
