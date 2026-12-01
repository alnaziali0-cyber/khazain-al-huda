import 'package:flutter/material.dart';

import '../../devotional/presentation/devotional_catalog_page.dart';

class ZiyaratPage extends StatelessWidget {
  const ZiyaratPage({super.key});

  @override
  Widget build(BuildContext context) => const DevotionalCatalogPage(
        contentType: 'ziyarat',
        title: 'الزيارات',
        description: 'فهرس الزيارات المأثورة بحسب أهل البيت والأيام والمناسبات، مع توثيق المصدر لكل نص.',
        categories: [
          DevotionalCategory('ahl_albayt', 'أهل البيت'),
          DevotionalCategory('weekdays', 'أيام الأسبوع'),
          DevotionalCategory('occasions', 'المناسبات'),
          DevotionalCategory('shrines', 'المراقد'),
          DevotionalCategory('general', 'عام'),
        ],
      );
}
