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
        Container(
          height: SizeConfig.widgetHeight(45),
          padding: EdgeInsets.symmetric(horizontal: SizeConfig.spacing(10)),
          child: TextField(
            textAlignVertical: TextAlignVertical.center,
            controller: controller.searchController,
            onChanged: controller.onSearch,
            onTapOutside: (event) {
              FocusManager.instance.primaryFocus?.unfocus();
            },
            style: TextStyle(
              fontSize: SizeConfig.font(14),
              color: Appcolors.primaryText,
            ),
            decoration: InputDecoration(
              isDense: true,
              hintText: AppStrings.text('market.searchHint'),
              hintStyle: TextStyle(
                fontSize: SizeConfig.font(14),
                color: Appcolors.secondaryText,
              ),
              prefixIcon: Icon(
                Icons.search,
                size: SizeConfig.icon(22),
                color: Appcolors.secondaryText,
              ),
              filled: true,
              fillColor: Appcolors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(SizeConfig.ui(10)),
                borderSide: BorderSide(color: Appcolors.border),
              ),
            ),
          ),
        ),
        SizedBox(height: SizeConfig.spacing(5)),
        SizedBox(
          height: SizeConfig.widgetHeight(46),
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: SizeConfig.spacing(12)),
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
                color: Appcolors.card,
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
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: SizeConfig.spacing(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.sort,
                            size: SizeConfig.icon(18),
                            color: Appcolors.secondaryText,
                          ),
                          Text(
                            '  ${AppStrings.text('market.sort')}',
                            style: TextStyle(color: Appcolors.primaryText),
                          ),
                        ],
                      ),
                    ),
                  ],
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
                separatorBuilder: (_, _) => const SizedBox.shrink(),
                itemBuilder: (context, index) {
                  if (index == items.length) {
                    return Padding(
                      padding: EdgeInsets.all(SizeConfig.spacing(18)),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final coin = items[index];
                  return Obx(
                    () => CoinTile(
                      coin: coin,
                      isSaved: saved.ids.contains(coin.id),
                      onWatch: () => saved.toggle(coin.id),
                      onTap: () => Get.to(() => CoinDetailScreen(coin: coin)),
                    ),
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
                  padding: EdgeInsets.all(SizeConfig.spacing(8)),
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
    padding: EdgeInsets.only(right: SizeConfig.spacing(8)),
    child: ChoiceChip(
      label: Text(label),
      selected: controller.filter.value == filter,
      onSelected: (_) => controller.setFilter(filter),
      showCheckmark: false,
      selectedColor: Appcolors.appTheme,
      backgroundColor: Appcolors.card,
      labelStyle: TextStyle(
        color: controller.filter.value == filter
            ? Colors.white
            : Appcolors.secondaryText,
      ),
      side: BorderSide(color: Appcolors.border),
    ),
  );
}
