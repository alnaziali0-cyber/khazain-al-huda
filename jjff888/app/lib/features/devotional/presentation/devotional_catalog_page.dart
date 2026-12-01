import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/khazaen_database.dart';
import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../favorites/application/favorites_controller.dart';
import '../../favorites/domain/favorite_item.dart';
import '../application/devotional_providers.dart';

class DevotionalCategory {
  const DevotionalCategory(this.key, this.label);
  final String key;
  final String label;
}

class DevotionalCatalogPage extends ConsumerStatefulWidget {
  const DevotionalCatalogPage({
    required this.contentType,
    required this.title,
    required this.description,
    required this.categories,
    super.key,
  });

  final String contentType;
  final String title;
  final String description;
  final List<DevotionalCategory> categories;

  @override
  ConsumerState<DevotionalCatalogPage> createState() => _DevotionalCatalogPageState();
}

class _DevotionalCatalogPageState extends ConsumerState<DevotionalCatalogPage> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _categoryKey;
  int? _weekdayIndex;
  bool _showSourceDetails = true;

  static const _weekdays = <int, String>{
    1: 'السبت',
    2: 'الأحد',
    3: 'الاثنين',
    4: 'الثلاثاء',
    5: 'الأربعاء',
    6: 'الخميس',
    7: 'الجمعة',
  };

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  DevotionalQuery get _filter => (
        contentType: widget.contentType,
        query: _query,
        categoryKey: _categoryKey,
        occasionKey: null,
        weekdayIndex: _categoryKey == 'weekdays' ? _weekdayIndex : null,
      );

  Future<void> _refresh() async {
    ref.invalidate(devotionalEntriesProvider(_filter));
    await ref.read(devotionalEntriesProvider(_filter).future);
  }

  void _openEntry(StoredContentEntry entry) {
    context.push(Uri(path: '/content', queryParameters: {'id': entry.id}).toString());
  }

  Future<void> _toggleFavorite(StoredContentEntry entry) async {
    final id = 'devotional:${entry.id}';
    final current = ref.read(favoritesProvider).any((item) => item.id == id);
    await ref.read(favoritesProvider.notifier).toggle(FavoriteItem(
      id: id,
      title: entry.title,
      category: widget.title,
      route: Uri(path: '/content', queryParameters: {'id': entry.id}).toString(),
      description: '${entry.sourceTitle} • ${entry.author}',
    ));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(current ? 'أُزيلت المادة من المفضلة.' : 'أُضيفت المادة إلى المفضلة.'),
      duration: const Duration(milliseconds: 900),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(devotionalEntriesProvider(_filter));
    final favorites = ref.watch(favoritesProvider);
    final isZiyarat = widget.contentType == 'ziyarat';

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: 'تحديث المحتوى',
            onPressed: () => ref.invalidate(devotionalEntriesProvider(_filter)),
            icon: const Icon(AppIcons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.navyDeep, AppColors.navy],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Icon(isZiyarat ? AppIcons.ziyarat : AppIcons.duas, color: AppColors.goldSoft, size: 32),
                  const SizedBox(width: 13),
                  Expanded(child: Text(widget.description, style: const TextStyle(color: Colors.white, height: 1.55))),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onChanged: (value) => setState(() => _query = value.trim()),
              decoration: InputDecoration(
                prefixIcon: const Icon(AppIcons.search),
                hintText: 'ابحث في العنوان والنص...',
                suffixIcon: _query.isEmpty ? null : IconButton(
                  tooltip: 'مسح البحث',
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _query = '');
                  },
                  icon: const Icon(AppIcons.close),
                ),
              ),
            ),
            const SizedBox(height: 13),
            Text('التصنيفات', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('الكل'),
                  selected: _categoryKey == null,
                  onSelected: (_) => setState(() {
                    _categoryKey = null;
                    _weekdayIndex = null;
                  }),
                ),
                ...widget.categories.map((category) => ChoiceChip(
                  label: Text(category.label),
                  selected: _categoryKey == category.key,
                  onSelected: (_) => setState(() {
                    _categoryKey = category.key;
                    _weekdayIndex = category.key == 'weekdays' ? (_weekdayIndex ?? 1) : null;
                  }),
                )),
              ],
            ),
            if (isZiyarat && _categoryKey == 'weekdays') ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                value: _weekdayIndex ?? 1,
                decoration: const InputDecoration(labelText: 'اختر يوم الأسبوع'),
                items: _weekdays.entries.map((entry) => DropdownMenuItem<int>(
                  value: entry.key,
                  child: Text(entry.value),
                )).toList(growable: false),
                onChanged: (value) => setState(() => _weekdayIndex = value),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: Text('المواد المعتمدة', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
                IconButton(
                  tooltip: _showSourceDetails ? 'إخفاء تفاصيل المصدر' : 'إظهار تفاصيل المصدر',
                  onPressed: () => setState(() => _showSourceDetails = !_showSourceDetails),
                  icon: Icon(_showSourceDetails ? Icons.menu_open : Icons.info_outline),
                ),
              ],
            ),
            entries.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => _CatalogMessage(
                icon: AppIcons.info,
                title: 'تعذر تحميل المحتوى',
                description: 'تحقق من قاعدة البيانات ثم أعد المحاولة.',
                actionLabel: 'إعادة المحاولة',
                onAction: () => ref.invalidate(devotionalEntriesProvider(_filter)),
              ),
              data: (items) => items.isEmpty
                  ? _CatalogMessage(
                      icon: AppIcons.book,
                      title: 'لا توجد مواد معتمدة في هذا التصنيف',
                      description: 'تظهر هنا النصوص التي استوردت بمصادرها واجتازت المراجعة التحريرية فقط. لا يضم التطبيق نصوصاً تجريبية على أنها مأثورة.',
                      actionLabel: 'استيراد محتوى للمراجعة',
                      onAction: () => context.push('/content-import'),
                      secondaryLabel: 'فتح المراجعة التحريرية',
                      onSecondary: () => context.push('/content-review'),
                    )
                  : Column(
                      children: items.map((entry) => _DevotionalEntryCard(
                        entry: entry,
                        showSourceDetails: _showSourceDetails,
                        isFavorite: favorites.any((item) => item.id == 'devotional:${entry.id}'),
                        weekdayLabel: entry.weekdayIndex == null ? null : _weekdays[entry.weekdayIndex],
                        onTap: () => _openEntry(entry),
                        onFavorite: () => _toggleFavorite(entry),
                      )).toList(growable: false),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DevotionalEntryCard extends StatelessWidget {
  const _DevotionalEntryCard({
    required this.entry,
    required this.showSourceDetails,
    required this.isFavorite,
    required this.onTap,
    required this.onFavorite,
    this.weekdayLabel,
  });

  final StoredContentEntry entry;
  final bool showSourceDetails;
  final bool isFavorite;
  final String? weekdayLabel;
  final VoidCallback onTap;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final category = _categoryLabel(entry.contentType, entry.categoryKey);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(entry.title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
                  IconButton(
                    tooltip: isFavorite ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                    onPressed: onFavorite,
                    icon: Icon(isFavorite ? AppIcons.favorite : AppIcons.favorites, color: isFavorite ? AppColors.gold : null),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  Chip(label: Text(category), visualDensity: VisualDensity.compact),
                  if (weekdayLabel != null) Chip(label: Text(weekdayLabel!), visualDensity: VisualDensity.compact),
                  if (entry.occasionKey != null) Chip(label: Text((entry.metadata['occasionLabel'] as String?) ?? entry.occasionKey!), visualDensity: VisualDensity.compact),
                ],
              ),
              if (showSourceDetails) ...[
                const SizedBox(height: 5),
                Text('المصدر: ${entry.sourceTitle}', style: Theme.of(context).textTheme.bodySmall),
                Text('المؤلف: ${entry.author} • ${entry.edition}', style: Theme.of(context).textTheme.bodySmall),
                if (entry.volume != null)
                  Text('المجلد: ${entry.volume}', style: Theme.of(context).textTheme.bodySmall),
                if (entry.page != null)
                  Text('الصفحة: ${entry.page}', style: Theme.of(context).textTheme.bodySmall),
              ],
              const SizedBox(height: 6),
              Text(entry.text, maxLines: 3, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.8)),
              const SizedBox(height: 5),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text('فتح القراءة', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _categoryLabel(String type, String? key) {
    if (type == 'dua') {
      return switch (key) {
        'daily' => 'أدعية يومية',
        'morning_evening' => 'الصباح والمساء',
        'prayer_taqibat' => 'تعقيبات الصلاة',
        'munajat' => 'المناجاة',
        'occasions' => 'المناسبات',
        'general' => 'عام',
        _ => 'غير مصنف',
      };
    }
    return switch (key) {
      'ahl_albayt' => 'زيارات أهل البيت',
      'weekdays' => 'زيارات الأيام',
      'occasions' => 'زيارات المناسبات',
      'shrines' => 'زيارات المراقد',
      'general' => 'عام',
      _ => 'غير مصنف',
    };
  }
}

class _CatalogMessage extends StatelessWidget {
  const _CatalogMessage({
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
    this.secondaryLabel,
    this.onSecondary,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Icon(icon, size: 42, color: AppColors.gold),
              const SizedBox(height: 10),
              Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800), textAlign: TextAlign.center),
              const SizedBox(height: 6),
              Text(description, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall?.copyWith(height: 1.6)),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: 14),
                FilledButton.icon(onPressed: onAction, icon: const Icon(Icons.file_upload_outlined), label: Text(actionLabel!)),
              ],
              if (secondaryLabel != null && onSecondary != null) ...[
                const SizedBox(height: 6),
                TextButton(onPressed: onSecondary, child: Text(secondaryLabel!)),
              ],
            ],
          ),
        ),
      );
}
