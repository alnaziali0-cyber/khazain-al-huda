import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/providers/theme_provider.dart';
import '../../../core/theme/app_colors.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          Text('التفضيلات', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 10),
          _SettingsGroup(
            title: 'المظهر والعرض',
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 4),
                child: Row(
                  children: [
                    const Icon(AppIcons.theme, color: AppColors.gold),
                    const SizedBox(width: 10),
                    Text('مظهر التطبيق', style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
              ),
              RadioListTile<ThemeMode>(
                dense: true,
                value: ThemeMode.system,
                groupValue: mode,
                onChanged: (value) {
                  if (value != null) ref.read(themeModeProvider.notifier).setMode(value);
                },
                title: const Text('حسب إعدادات الجهاز'),
              ),
              RadioListTile<ThemeMode>(
                dense: true,
                value: ThemeMode.light,
                groupValue: mode,
                onChanged: (value) {
                  if (value != null) ref.read(themeModeProvider.notifier).setMode(value);
                },
                title: const Text('الأبيض اللؤلؤي'),
                secondary: const Icon(AppIcons.sun),
              ),
              RadioListTile<ThemeMode>(
                dense: true,
                value: ThemeMode.dark,
                groupValue: mode,
                onChanged: (value) {
                  if (value != null) ref.read(themeModeProvider.notifier).setMode(value);
                },
                title: const Text('الأخضر الليلي'),
                secondary: const Icon(AppIcons.moon),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _SettingsGroup(
            title: 'المواقيت والتقويم',
            children: [
              _SettingsEntry(
                icon: AppIcons.location,
                title: 'الموقع وأوقات الصلاة',
                subtitle: 'إدارة الموقع والمنطقة الزمنية وطريقة الحساب',
                onTap: () => context.push('/prayer'),
              ),
              _SettingsEntry(
                icon: AppIcons.calendar,
                title: 'تصحيح التاريخ الهجري',
                subtitle: 'تعديل بداية الشهر يدوياً بمقدار يومين كحد أقصى',
                onTap: () => context.push('/hijri'),
              ),
              _SettingsEntry(
                icon: AppIcons.qibla,
                title: 'اتجاه القبلة',
                subtitle: 'فتح البوصلة وقراءة المستشعر',
                onTap: () => context.push('/qibla'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _SettingsGroup(
            title: 'المحتوى والملفات',
            children: [
              _SettingsEntry(
                icon: AppIcons.download,
                title: 'استيراد المحتوى',
                subtitle: 'إضافة حزم JSON إلى قائمة المراجعة',
                onTap: () => context.push('/content-import'),
              ),
              _SettingsEntry(
                icon: AppIcons.cloud,
                title: 'تحديثات المحتوى المعتمد',
                subtitle: 'جلب الإصدارات المنشورة والتحقق من سلامتها',
                onTap: () => context.push('/content-updates'),
              ),
              _SettingsEntry(
                icon: AppIcons.library,
                title: 'مكتبة الأيقونات',
                subtitle: 'معاينة رموز التطبيق المتجهية',
                onTap: () => context.push('/icon-catalog'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _SettingsGroup(
            title: 'الحساب والصيانة',
            children: [
              _SettingsEntry(
                icon: AppIcons.cloud,
                title: 'الحساب والمزامنة',
                subtitle: 'مزامنة المفضلة وعلامات القراءة بين أجهزتك',
                onTap: () => context.push('/account-sync'),
              ),
              _SettingsEntry(
                icon: AppIcons.shield,
                title: 'تشخيص التطبيق',
                subtitle: 'فحص قاعدة البيانات والمحتوى والمزامنة محلياً',
                onTap: () => context.push('/diagnostics'),
              ),
              _SettingsEntry(
                icon: AppIcons.info,
                title: 'حول خزائن الهدى',
                subtitle: 'معلومات الإصدار وحالة التكامل',
                onTap: () => showAboutDialog(
                  context: context,
                  applicationName: 'خزائن الهدى',
                  applicationVersion: '1.0.0+14',
                  applicationIcon: Image.asset(
                    'assets/brand/khazaen_logo.png',
                    width: 44,
                    height: 44,
                  ),
                  children: const [
                    Text('تطبيق عربي للقرآن والأدعية والزيارات والمكتبة والخدمات التعبدية.'),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              'خزائن الهدى • الإصدار 1.0.0+14',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 2, bottom: 8),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var index = 0; index < children.length; index++) ...[
                  if (index > 0) const Divider(height: 1, indent: 16, endIndent: 16),
                  children[index],
                ],
              ],
            ),
          ),
        ],
      );
}

class _SettingsEntry extends StatelessWidget {
  const _SettingsEntry({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.gold.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Icon(icon, color: Theme.of(context).colorScheme.primary, size: 21),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        subtitle: Text(
          subtitle,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11),
        ),
        trailing: const Icon(AppIcons.chevron, size: 19),
      );
}
