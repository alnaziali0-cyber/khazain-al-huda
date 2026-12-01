import 'package:flutter/material.dart';

import '../../../core/icons/app_icons.dart';
import '../../../core/theme/app_colors.dart';

class WallpapersPage extends StatelessWidget {
  const WallpapersPage({super.key});

  static const _wallpapers = <_WallpaperItem>[
    _WallpaperItem(
      title: 'قبة الروضة',
      description: 'مشهد للقبة في أجواء هادئة',
      imageUrl: 'https://lh3.googleusercontent.com/aida/ALJJyrDhpdgHV0MqIav6E9SeutOiLI-a-HIqJt5Q0XeFQwNJlpS5ZvkPTXp3yz1EnVyE9yq0SosP6Pae0c_2WglgZHorVNuCktcgSLlZdpn_Kqprfpaf8DnM4ecrnL9NMqAewOswQEtj_y9w7QG57_pYK9s_M8430dCSxF_gGLtCulZBLnUGIo7LFr8ebtrcgZaec1aAPR5Eq4ekH571rg4Nq6StXHW_6S40kuEkCAeXvHO8bF6MvWjE-0w',
    ),
    _WallpaperItem(
      title: 'فانوس الصحن',
      description: 'إضاءة دافئة في أروقة الصحن',
      imageUrl: 'https://lh3.googleusercontent.com/aida/ALJJyrD2dPJ6qEP7vjjc0ttx79RJWI5LW1vS9h0yVg0rigSyQGQLTlQ7KFSUIejhyo-wfwvYzGR3IuaFq07xJh-J_GH9cwbknsxP9hvzHSa26GW_IMCRufpH9kiEPwmNZmB-7_cuDyXHyrYDQB_5wUrM-TGb3b1OywXA-Oyj65miz2_dLGaLeKMumB586hN3D7vrc3tt8O5KgXHisPH8kFwCcrjHwmVu2w4GamuRqW4SmQwUR2iE2KlJqL1X1CbFyK9v6lI',
    ),
    _WallpaperItem(
      title: 'هلال الفجر',
      description: 'هلال في مشهد الفجر',
      imageUrl: 'https://lh3.googleusercontent.com/aida/ALJJyrC0jb2O_DEcXvenf7ZqRsKVDwwbbk8dOMq3jfEODccsqlBxe_xLN2bq1LmOkoZa1qli1OdJZGlzJSeHKitUXgqA9mPaa8JYwfXD4L2sLJAU5ZSRycEkfXvcbFato4Hq95GBUxS5rCgDOMO2ETo60oZ8uFBo0-QrlwCe7a9eg68c-LWdvdSaNAa8TbJ5SMCw59lvyv3bRDnC44BLE8WeyxoOqEWxC0Q07VV9vUDz8Ly4HK-tqCjSeim31my3K35l2A',
    ),
    _WallpaperItem(
      title: 'القبة الذهبية',
      description: 'تفاصيل معمارية بلون ذهبي',
      imageUrl: 'https://lh3.googleusercontent.com/aida/ALJJyrDbSzwp1-otoCgftZ3ANaUKe0UZduubkUr6Lgf40NH47QbQEsE2iJozGR9L1ypfwqy8ugf-le59VUcidHrWzSQFnLVB-CwLXGqQx5-M_L6UIb2y_NVr3WrNXqEEaAYwra2L4low23Bv1B9Q_zIWV6KUjptWwpblamR5tyq3icD0T2h-NYiU7LYoTugCQ07vvkbfsLVMUql4Z7P2WBiiQ6FX5VOrEI4PLxyNeseA8YH6GbN03OC02WlO-ewd',
    ),
    _WallpaperItem(
      title: 'أقواس النور',
      description: 'أقواس وزخارف إسلامية',
      imageUrl: 'https://lh3.googleusercontent.com/aida/ALJJyrAYKB3u98DRgyLgLOX_GWSALYFP7DWifDTcBRTKf7-HA6dmQiefM5X1t5U7iu9f6V4ignRf8QNkq8Zcr0tLWFdPCnDzGWLwVY-H3V2iIk6jL4rLXgm1afuG6u1wdpCmVPDyi8Mcf_TTKEtBTm-ePVmPBYPcSRbdOHgmUjzLaYIgPeC_GC-TcihFgDEGhDJQlr-8D-P4tKnG58MrTK6NGluwKFaI50u-Ns5He4PiD4GPMl_K-kfYw2A2jiUV',
    ),
    _WallpaperItem(
      title: 'الصحن ليلاً',
      description: 'مشهد ليلي للصحن الشريف',
      imageUrl: 'https://lh3.googleusercontent.com/aida/ALJJyrDVTSFaginwns27yNgTWhK6f55g0kWGK-73jKwYuYntfa2ueKNkMK9_tvuFwuHMpfMUYWJ5UL0wONUbdJbY_quDJcQv3nqCS8LqstcJJDqhf1zKtOkfxOX3X2LGS7Xr__BvUix74LsO7GaYsnrcIpaAYazz7ZeBFX_7aY-ZzpamTnYZsWIL-RyK0NFW8HOXTlQmcoltQjUzFhQELno-X0xLuNqYMSpe5e61gFtFw2ukNJa5upop47WQOVz7',
    ),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الخلفيات')),
        body: LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 900
                ? 3
                : constraints.maxWidth >= 600
                    ? 2
                    : 1;
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                Text(
                  'خلفيات إسلامية',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'معاينة الصور المرفقة بتصميم Stitch. لم تُرفق ملفات الصور الأصلية داخل أرشيف المشروع.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _wallpapers.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: columns == 1 ? 0.92 : 0.76,
                  ),
                  itemBuilder: (context, index) => _WallpaperCard(item: _wallpapers[index]),
                ),
              ],
            );
          },
        ),
      );
}

class _WallpaperItem {
  const _WallpaperItem({
    required this.title,
    required this.description,
    required this.imageUrl,
  });
  final String title;
  final String description;
  final String imageUrl;
}

class _WallpaperCard extends StatelessWidget {
  const _WallpaperCard({required this.item});
  final _WallpaperItem item;

  @override
  Widget build(BuildContext context) => Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => showDialog<void>(
            context: context,
            builder: (context) => Dialog(
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AspectRatio(
                    aspectRatio: 3 / 4,
                    child: Image.network(
                      item.imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const _WallpaperUnavailable(),
                      loadingBuilder: (context, child, progress) => progress == null
                          ? child
                          : const Center(child: CircularProgressIndicator()),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('إغلاق'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Image.network(
                  item.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const _WallpaperUnavailable(),
                  loadingBuilder: (context, child, progress) => progress == null
                      ? child
                      : const Center(child: CircularProgressIndicator()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const Icon(AppIcons.wallpaper, color: AppColors.gold, size: 20),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.title, style: const TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(
                            item.description,
                            style: Theme.of(context).textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.open_in_full_rounded, size: 18),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _WallpaperUnavailable extends StatelessWidget {
  const _WallpaperUnavailable();

  @override
  Widget build(BuildContext context) => Container(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        alignment: Alignment.center,
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(AppIcons.wallpaper, size: 38, color: AppColors.gold),
            const SizedBox(height: 8),
            Text(
              'تعذر تحميل معاينة الصورة',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
}
