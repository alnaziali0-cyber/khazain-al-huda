import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../application/tasbih_controller.dart';

class TasbihPage extends ConsumerWidget {
  const TasbihPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(tasbihCountProvider);
    final progress = count == 0 ? 0 : ((count - 1) % 33) + 1;

    return Scaffold(
      appBar: AppBar(title: const Text('المسبحة الإلكترونية')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.navyDeep, AppColors.navy, AppColors.navySoft],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(28),
            ),
            child: Column(
              children: [
                const Icon(AppIcons.duas, color: AppColors.goldSoft, size: 34),
                const SizedBox(height: 10),
                const Text('التسبيح والذكر', style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 18),
                Text(
                  '$count',
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(color: Colors.white, fontSize: 58, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text('الدورة الحالية: $progress من 33', style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: LinearProgressIndicator(
                    value: progress / 33,
                    minHeight: 7,
                    backgroundColor: Colors.white24,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.goldSoft),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Semantics(
            button: true,
            label: 'زيادة عدد التسبيحات',
            child: SizedBox(
              height: 176,
              child: Center(
                child: Material(
                  color: AppColors.gold,
                  shape: const CircleBorder(),
                  elevation: 5,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => ref.read(tasbihCountProvider.notifier).increment(),
                    child: const SizedBox(
                      width: 150,
                      height: 150,
                      child: Center(child: Icon(AppIcons.touch, size: 48, color: AppColors.navyDeep)),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: count == 0 ? null : () => _confirmReset(context, ref),
            icon: const Icon(AppIcons.refresh),
            label: const Text('تصفير العداد'),
          ),
          const SizedBox(height: 12),
          Text(
            'يُحفظ العدد على هذا الجهاز تلقائياً. هذا العداد أداة مساعدة ولا يضيف نصوص أذكار من تلقاء نفسه.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تصفير العداد؟'),
        content: const Text('سيتم إعادة العدد المحفوظ إلى الصفر.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('تصفير')),
        ],
      ),
    );
    if (confirmed == true) await ref.read(tasbihCountProvider.notifier).reset();
  }
}
