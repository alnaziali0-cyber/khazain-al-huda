import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';

class SectionsPage extends StatelessWidget {
  const SectionsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الأقسام')),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 720 ? 3 : 2;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                Text('مكتبة العبادات', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 18),
                _SectionGroup(
                  title: 'العبادات اليومية',
                  subtitle: 'القراءة والذكر والزيارة',
                  columns: columns,
                  items: const [
                    _SectionItem(
                      'القرآن الكريم',
                      'المصحف والعلامات',
                      AppIcons.quran,
                      '/quran',
                    ),
                    _SectionItem('الأدعية', 'الأدعية والمناجاة', AppIcons.duas, '/duas'),
                    _SectionItem('الزيارات', 'زيارات أهل البيت', AppIcons.ziyarat, '/ziyarat'),
                    _SectionItem('المسبحة', 'عداد التسبيح', AppIcons.touch, '/tasbih'),
                  ],
                ),
                const SizedBox(height: 22),
                _SectionGroup(
                  title: 'المواقيت والتقويم',
                  subtitle: 'تنظيم الوقت والاتجاه',
                  columns: columns,
                  items: const [
                    _SectionItem(
                      'التقويم الهجري',
                      'التاريخ والتصحيح',
                      AppIcons.calendar,
                      '/hijri',
                    ),
                    _SectionItem('أوقات الصلاة', 'الموقع والحساب', AppIcons.prayer, '/prayer'),
                    _SectionItem('القبلة', 'اتجاه القبلة بالبوصلة', AppIcons.qibla, '/qibla'),
                  ],
                ),
                const SizedBox(height: 22),
                _SectionGroup(
                  title: 'المكتبة والوسائط',
                  subtitle: 'المصادر والمواد المعتمدة',
                  columns: columns,
                  items: const [
                    _SectionItem(
                      'المكتبة الإسلامية',
                      'كتب وفصول ومراجع',
                      AppIcons.library,
                      '/library',
                    ),
                    _SectionItem('الصوتيات', 'تلاوات وأدعية', AppIcons.audio, '/audio'),
                    _SectionItem(
                      'الخلفيات',
                      'معاينة الخلفيات المتاحة',
                      AppIcons.wallpaper,
                      '/wallpapers',
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Card(
                  child: ListTile(
                    leading: const Icon(AppIcons.info, color: AppColors.gold),
                    title: const Text('عن محتوى الأقسام'),
                    subtitle: const Text('تُعرض الأقسام المرتبطة بصفحات وخدمات موجودة فعلياً في هذا الإصدار.'),
                    isThreeLine: true,
                  ),
                ),
              ],
            );
          },
        ),
      );
}

class _SectionGroup extends StatelessWidget {
  const _SectionGroup({
    required this.title,
    required this.subtitle,
    required this.items,
    required this.columns,
  });
  final String title;
  final String subtitle;
  final List<_SectionItem> items;
  final int columns;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 3),
          Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 10),
          GridView.builder(
            itemCount: items.length,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: columns == 2 ? 1.55 : 1.7,
            ),
            itemBuilder: (context, index) => _SectionTile(item: items[index]),
          ),
        ],
      );
}

class _SectionItem {
  const _SectionItem(this.title, this.subtitle, this.icon, this.route);
  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
}

class _SectionTile extends StatelessWidget {
  const _SectionTile({required this.item});
  final _SectionItem item;

  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          onTap: () => context.push(item.route),
          borderRadius: BorderRadius.circular(17),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.navy.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(item.icon, color: Theme.of(context).colorScheme.primary, size: 22),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10),
                      ),
                    ],
                  ),
                ),
                const Icon(AppIcons.chevron, size: 17),
              ],
            ),
          ),
        ),
      );
}
