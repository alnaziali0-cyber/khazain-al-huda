import 'package:flutter/material.dart';

import '../../devotional/presentation/devotional_catalog_page.dart';

class DuasPage extends StatelessWidget {
  const DuasPage({super.key});

  @override
  Widget build(BuildContext context) => const DevotionalCatalogPage(
        contentType: 'dua',
        title: 'الأدعية والمناجاة',
        description: 'مكتبة الأدعية بمصادرها وطبعاتها المعتمدة، مع البحث والتصنيف وحفظ المفضلة.',
        categories: [
          DevotionalCategory('daily', 'يومية'),
          DevotionalCategory('morning_evening', 'الصباح والمساء'),
          DevotionalCategory('prayer_taqibat', 'تعقيبات الصلاة'),
          DevotionalCategory('munajat', 'المناجاة'),
          DevotionalCategory('occasions', 'المناسبات'),
          DevotionalCategory('general', 'عام'),
        ],
      );
}
