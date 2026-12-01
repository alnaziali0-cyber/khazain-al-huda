import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:true_compass/true_compass.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../prayer/application/prayer_settings_controller.dart';
import '../../prayer/application/prayer_times_service.dart';

class QiblaPage extends ConsumerWidget {
  const QiblaPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(prayerAppSettingsProvider);
    if (!settings.hasLocation) {
      return Scaffold(
        appBar: AppBar(title: const Text('اتجاه القبلة')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(AppIcons.qibla, color: AppColors.gold, size: 64),
                const SizedBox(height: 16),
                const Text('حدد موقعك أولاً', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text('يحتاج حساب اتجاه القبلة إلى إحداثيات صحيحة. يمكن ضبط الموقع من صفحة مواقيت الصلاة.'),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => context.push('/prayer'),
                  icon: const Icon(AppIcons.location),
                  label: const Text('إعداد الموقع'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final bearing = const PrayerTimesService().qiblaBearing(
      settings.latitude!,
      settings.longitude!,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('اتجاه القبلة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Text(settings.locationLabel ?? 'الموقع المحدد', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text('اتجاه القبلة من الشمال الحقيقي', style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 4),
                  Text('${bearing.toStringAsFixed(1)}°', style: Theme.of(context).textTheme.headlineMedium),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          _LiveQiblaCompass(
            key: ValueKey('${settings.latitude}:${settings.longitude}'),
            latitude: settings.latitude!,
            longitude: settings.longitude!,
            qiblaBearing: bearing,
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(AppIcons.info, color: AppColors.gold),
              title: const Text('تحسين دقة البوصلة'),
              subtitle: const Text('أبعد الهاتف عن المغناطيس والمعادن ومكبرات الصوت. عند ظهور تنبيه المعايرة، حرّك الهاتف على شكل الرقم 8 ثم أعد تثبيته بشكل مريح.'),
              isThreeLine: true,
            ),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => context.push('/prayer'),
            icon: const Icon(AppIcons.location),
            label: const Text('تغيير الموقع'),
          ),
        ],
      ),
    );
  }
}

class _LiveQiblaCompass extends StatefulWidget {
  const _LiveQiblaCompass({
    required this.latitude,
    required this.longitude,
    required this.qiblaBearing,
    super.key,
  });

  final double latitude;
  final double longitude;
  final double qiblaBearing;

  @override
  State<_LiveQiblaCompass> createState() => _LiveQiblaCompassState();
}

class _LiveQiblaCompassState extends State<_LiveQiblaCompass> {
  late final TrueCompass _compass;
  CompassAvailability? _availability;
  String? _availabilityError;

  @override
  void initState() {
    super.initState();
    _compass = TrueCompass(
      options: CompassOptions(
        location: CompassLocation(
          latitude: widget.latitude,
          longitude: widget.longitude,
        ),
        smoothing: CompassSmoothing.circularAverage(window: 8),
      ),
    );
    _checkAvailability();
  }

  Future<void> _checkAvailability() async {
    try {
      final result = await _compass.checkAvailability();
      if (mounted) setState(() => _availability = result);
    } catch (error) {
      if (mounted) setState(() => _availabilityError = error.toString());
    }
  }

  Future<void> _requestPermission() async {
    try {
      await _compass.requestPermission();
      await _checkAvailability();
    } catch (error) {
      if (mounted) setState(() => _availabilityError = error.toString());
    }
  }

  @override
  void dispose() {
    unawaited(_compass.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_availabilityError != null && _availability == null) {
      return _CompassUnavailable(message: 'تعذر تهيئة البوصلة: $_availabilityError');
    }

    if (_availability == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Column(
            children: [
              SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2)),
              SizedBox(height: 12),
              Text('جارٍ فحص مستشعر البوصلة…'),
            ],
          ),
        ),
      );
    }

    if (_availability == CompassAvailability.permissionRequired) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            children: [
              const Icon(Icons.screen_rotation_alt, size: 44, color: AppColors.gold),
              const SizedBox(height: 8),
              const Text('يلزم السماح باستخدام مستشعر الاتجاه', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              FilledButton(onPressed: _requestPermission, child: const Text('تفعيل البوصلة')),
            ],
          ),
        ),
      );
    }

    if (_availability == CompassAvailability.noSensor ||
        _availability == CompassAvailability.unsupported ||
        _availability == CompassAvailability.insecureContext ||
        _availability == CompassAvailability.permissionDenied) {
      return _CompassUnavailable(message: _availabilityLabel(_availability!));
    }

    return StreamBuilder<CompassHeading>(
      stream: _compass.headings,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _CompassUnavailable(message: 'تعذر قراءة مستشعر البوصلة: ${snapshot.error}');
        }
        if (!snapshot.hasData) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Column(
                children: [
                  SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2)),
                  SizedBox(height: 12),
                  Text('بانتظار قراءة مستشعر البوصلة…'),
                ],
              ),
            ),
          );
        }

        final heading = snapshot.data!;
        final currentHeading = heading.trueHeading;
        if (currentHeading == null || !currentHeading.isFinite) {
          return const _CompassUnavailable(
            message: 'لم تتوفر قراءة موثوقة للشمال الحقيقي من المستشعر. استخدم زاوية القبلة الرقمية، ولا تعتمد على اتجاه مغناطيسي غير مصحح.',
          );
        }
        final relativeDegrees = _shortestAngle(widget.qiblaBearing - currentHeading);
        final isCalibrating = heading.needsCalibration;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                SizedBox(
                  width: 260,
                  height: 260,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: AppColors.gold.withValues(alpha: 0.55), width: 2),
                        ),
                      ),
                      const Positioned(top: 12, child: Text('N', style: TextStyle(fontWeight: FontWeight.w800))),
                      const Positioned(bottom: 12, child: Text('S')),
                      const Positioned(left: 12, child: Text('W')),
                      const Positioned(right: 12, child: Text('E')),
                      Transform.rotate(
                        angle: relativeDegrees * math.pi / 180,
                        child: const Icon(Icons.navigation_rounded, size: 116, color: AppColors.gold),
                      ),
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          shape: BoxShape.circle,
                          border: Border.all(color: Theme.of(context).dividerColor),
                        ),
                        child: const Icon(AppIcons.mosque, color: AppColors.navy),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text('اتجاه الجهاز من الشمال الحقيقي: ${currentHeading.toStringAsFixed(1)}°', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('حالة المستشعر: ${heading.accuracy.name}', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 4),
                Text('حرّك الهاتف حتى يتجه السهم نحو القبلة', style: Theme.of(context).textTheme.bodySmall),
                if (isCalibrating) ...[
                  const SizedBox(height: 12),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.warning_amber_rounded, color: Colors.orange),
                      SizedBox(width: 6),
                      Flexible(child: Text('تحتاج البوصلة إلى معايرة الجهاز')),
                    ],
                  ),
                ],
                if (_availabilityError != null) ...[
                  const SizedBox(height: 8),
                  Text(_availabilityError!, style: Theme.of(context).textTheme.bodySmall),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  double _shortestAngle(double degrees) => ((degrees + 540) % 360) - 180;

  String _availabilityLabel(CompassAvailability value) {
    return switch (value) {
      CompassAvailability.noSensor => 'هذا الجهاز لا يحتوي على مستشعر بوصلة متاح.',
      CompassAvailability.unsupported => 'البوصلة غير مدعومة على هذه المنصة.',
      CompassAvailability.insecureContext => 'تحتاج البوصلة على الويب إلى اتصال HTTPS.',
      CompassAvailability.permissionDenied => 'تم رفض إذن مستشعر الاتجاه.',
      _ => 'البوصلة غير متاحة حالياً.',
    };
  }
}

class _CompassUnavailable extends StatelessWidget {
  const _CompassUnavailable({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              const Icon(Icons.explore_off_outlined, size: 46, color: AppColors.gold),
              const SizedBox(height: 10),
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 8),
              const Text('يمكنك الاعتماد على زاوية القبلة الرقمية المعروضة أعلى الصفحة عند عدم توفر المستشعر.', textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}
