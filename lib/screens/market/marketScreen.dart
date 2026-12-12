import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import '../../colors/appColors.dart';
import '../../controllers/marketController.dart';
import '../../controllers/watchlistController.dart';
import '../../displaySize/size.dart';
import '../../widgets/coinTile.dart';
import '../../widgets/emptyWidget.dart';
import '../../widgets/errorWidget.dart';
import '../../widgets/loadingWidget.dart';
import '../coinDetails/coinDetailScreen.dart';
import '../../utils/appStrings.dart';

class MarketScreen extends StatefulWidget {
  const MarketScreen({super.key});
  @override
  State<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends State<MarketScreen> {
  final controller = Get.find<MarketController>();
  final saved = Get.find<WatchlistController>();
  final scroll = ScrollController();
  @override
  void initState() {
    super.initState();
    scroll.addListener(() {
      if (scroll.position.pixels > scroll.position.maxScrollExtent - 500) {
        controller.load();
      }
    });
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: TextField(
            controller: controller.searchController,
            onChanged: controller.onSearch,
            decoration: InputDecoration(
              hintText: AppStrings.text('market.searchHint'),
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Appcolors.cardFor(context),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(SizeConfig.ui(14)),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        SizedBox(height: SizeConfig.spacing(2)),
        SizedBox(
          height: 46,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              Obx(
                () => _filterChip(
                  AppStrings.text('market.filterAll'),
                  MarketFilter.all,
                ),
              ),
              Obx(
                () => _filterChip(
                  AppStrings.text('market.filterGainers'),
                  MarketFilter.gainers,
                ),
              ),
              Obx(
                () => _filterChip(
                  AppStrings.text('market.filterLosers'),
                  MarketFilter.losers,
                ),
              ),
              PopupMenuButton<MarketSort>(
                initialValue: controller.sort.value,
                onSelected: controller.setSort,
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: MarketSort.rank,
                    child: Text(AppStrings.text('market.sortRank')),
                  ),
                  PopupMenuItem(
                    value: MarketSort.price,
                    child: Text(AppStrings.text('market.sortPrice')),
                  ),
                  PopupMenuItem(
                    value: MarketSort.marketCap,
                    child: Text(AppStrings.text('market.sortMarketCap')),
                  ),
                  PopupMenuItem(
                    value: MarketSort.volume,
                    child: Text(AppStrings.text('market.sortVolume')),
                  ),
                  PopupMenuItem(
                    value: MarketSort.change,
                    child: Text(AppStrings.text('market.sortChange')),
                  ),
                ],
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      Icon(Icons.sort, size: 18),
                      Text('  ${AppStrings.text('market.sort')}'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Obx(() {
            if (controller.loading.value && controller.visible.isEmpty) {
              return const LoadingWidget();
            }
            if (controller.error.value.isNotEmpty &&
                controller.visible.isEmpty) {
              return AppErrorWidget(
                message: controller.error.value,
                onRetry: () => controller.load(reset: true),
              );
            }
            if (controller.visible.isEmpty) {
              return EmptyWidget(
                message: AppStrings.text(
                  controller.query.value.isEmpty
                      ? 'market.noData'
                      : 'market.noMatches',
                ),
              );
            }
            final items = controller.visible.toList();
            final searchMode = controller.query.value.trim().isNotEmpty;
            return RefreshIndicator(
              onRefresh: () async {
                if (searchMode) {
                  controller.onSearch(controller.query.value);
                } else {
                  await controller.load(reset: true);
                }
              },
              child: ListView.separated(
                controller: scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount:
                    items.length + (controller.loadingMore.value ? 1 : 0),
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, indent: 66),
                itemBuilder: (context, index) {
                  if (index == items.length) {
                    return const Padding(
                      padding: EdgeInsets.all(18),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final coin = items[index];
                  return CoinTile(
                    coin: coin,
                    isSaved: saved.ids.contains(coin.id),
                    onWatch: () => saved.toggle(coin.id),
                    onTap: () => Get.to(() => CoinDetailScreen(coin: coin)),
                  );
                },
              ),
            );
          }),
        ),
        Obx(
          () =>
              controller.error.value.isNotEmpty && controller.visible.isNotEmpty
              ? Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    AppStrings.text(
                      'market.refreshIssue',
                      values: {'error': controller.error.value},
                    ),
                    style: const TextStyle(color: Appcolors.negative),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _filterChip(String label, MarketFilter filter) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: ChoiceChip(
      label: Text(label),
      selected: controller.filter.value == filter,
      onSelected: (_) => controller.setFilter(filter),
    ),
  );
}
