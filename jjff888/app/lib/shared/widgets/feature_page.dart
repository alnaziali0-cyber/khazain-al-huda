import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/icons/app_icons.dart';
import '../../features/favorites/application/favorites_controller.dart';
import '../../features/favorites/domain/favorite_item.dart';

class FeatureItem {
  const FeatureItem({
    required this.icon,
    required this.title,
    required this.description,
    this.status,
    this.favoriteId,
    this.route,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? status;
  final String? favoriteId;
  final String? route;
}

class FeaturePage extends ConsumerWidget {
  const FeaturePage({
    required this.title,
    required this.description,
    required this.icon,
    required this.items,
    this.note,
    super.key,
  });

  final String title;
  final String description;
  final IconData icon;
  final List<FeatureItem> items;
  final String? note;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? AppColors.darkCard : AppColors.pearlCard;
    final favorites = ref.watch(favoritesProvider);

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : const Color(0xFFF0EBDD),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              children: [
                Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(17),
                  ),
                  child: Icon(icon, color: isDark ? AppColors.goldSoft : AppColors.navy, size: 28),
                ),
                const SizedBox(width: 14),
                Expanded(child: Text(description, style: Theme.of(context).textTheme.bodyMedium)),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Text('استكشف القسم', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          ...items.map((item) {
            final isSaved = item.favoriteId != null && favorites.any((entry) => entry.id == item.favoriteId);
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                color: cardColor,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(15, 13, 15, 13),
                  child: Row(
                    children: [
                      Icon(item.icon, size: 25, color: Theme.of(context).colorScheme.primary),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item.title, style: Theme.of(context).textTheme.titleMedium),
                            const SizedBox(height: 4),
                            Text(item.description, style: Theme.of(context).textTheme.bodySmall),
                            if (item.status != null) ...[
                              const SizedBox(height: 7),
                              Text(item.status!, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: AppColors.gold)),
                            ],
                          ],
                        ),
                      ),
                      if (item.favoriteId != null)
                        IconButton(
                          tooltip: isSaved ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                          onPressed: () async {
                            final record = FavoriteItem(
                              id: item.favoriteId!,
                              title: item.title,
                              category: title,
                              route: item.route ?? '/sections',
                              description: item.description,
                            );
                            await ref.read(favoritesProvider.notifier).toggle(record);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(isSaved ? 'أُزيل من المفضلة' : 'أُضيف إلى المفضلة'),
                                  duration: const Duration(milliseconds: 900),
                                ),
                              );
                            }
                          },
                          icon: Icon(isSaved ? AppIcons.favorite : AppIcons.favorites,
                              color: isSaved ? AppColors.gold : Theme.of(context).colorScheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ),
            );
          }),
          if (note != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(15),
              decoration: BoxDecoration(
                border: Border.all(color: Theme.of(context).dividerColor),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(AppIcons.info, size: 20, color: AppColors.gold),
                  const SizedBox(width: 10),
                  Expanded(child: Text(note!, style: Theme.of(context).textTheme.bodySmall)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
