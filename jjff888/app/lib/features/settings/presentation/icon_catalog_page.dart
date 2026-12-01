import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';

class IconCatalogPage extends StatelessWidget {
  const IconCatalogPage({super.key});

  @override
  Widget build(BuildContext context) {
    final categories = <String>[
      'التنقل',
      'العبادة والمعرفة',
      'الصوت والملفات',
      'أدوات عامة',
      'الحالة والأمان',
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('مكتبة الأيقونات')),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 900
              ? 6
              : constraints.maxWidth >= 600
                  ? 5
                  : 3;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.navy,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  children: [
                    Icon(AppIcons.sections, color: AppColors.goldSoft, size: 28),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'أيقونات متجهية موحّدة من مكتبة Material Symbols، وليست صوراً عشوائية.',
                        style: TextStyle(color: Colors.white, height: 1.45),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              for (final category in categories) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 9, top: 8),
                  child: Text(category, style: Theme.of(context).textTheme.titleMedium),
                ),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: AppIcons.catalog.where((item) => item.category == category).length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 9,
                    mainAxisSpacing: 9,
                    childAspectRatio: 0.92,
                  ),
                  itemBuilder: (context, index) {
                    final entries = AppIcons.catalog.where((item) => item.category == category).toList();
                    final entry = entries[index];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(entry.icon, size: 28, color: Theme.of(context).colorScheme.primary),
                            const SizedBox(height: 8),
                            Text(
                              entry.label,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: 10),
              Text(
                '${AppIcons.catalog.length} رمزاً منظماً حسب الوظيفة.',
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          );
        },
      ),
    );
  }
}
