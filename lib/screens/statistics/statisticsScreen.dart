import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import '../../colors/appColors.dart';
import '../../controllers/statisticsController.dart';
import '../../displaySize/size.dart';
import '../../utils/numberFormatter.dart';
import '../../widgets/coinTile.dart';
import '../../widgets/emptyWidget.dart';
import '../../widgets/errorWidget.dart';
import '../../widgets/loadingWidget.dart';
import '../coinDetails/coinDetailScreen.dart';
import '../../controllers/watchlistController.dart';
import '../../utils/appStrings.dart';

class StatisticsScreen extends StatelessWidget {
  const StatisticsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    final controller = Get.find<StatisticsController>();
    return Obx(() {
      if (controller.loading.value &&
          controller.summary.value.activeCoins == 0) {
        return const LoadingWidget();
      }
      if (controller.error.value.isNotEmpty &&
          controller.summary.value.activeCoins == 0) {
        return AppErrorWidget(
          message: controller.error.value,
          onRetry: controller.load,
        );
      }
      final summary = controller.summary.value;
      return RefreshIndicator(
        onRefresh: controller.load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (controller.isPartial.value)
              Card(
                color: Appcolors.cardFor(context),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    AppStrings.text(
                      'statistics.partialData',
                      values: {'count': '${summary.activeCoins}'},
                    ),
                    style: TextStyle(
                      color: Appcolors.secondaryTextFor(context),
                    ),
                  ),
                ),
              ),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _stat(
                  context,
                  AppStrings.text(
                    controller.isPartial.value
                        ? 'statistics.loadedMarketCap'
                        : 'statistics.totalMarketCap',
                  ),
                  compactNumber(summary.marketCap),
                  AppStrings.text(
                    'statistics.change24h',
                    values: {'change': percentText(summary.change)},
                  ),
                  summary.change >= 0,
                ),
                _stat(
                  context,
                  AppStrings.text(
                    controller.isPartial.value
                        ? 'statistics.loadedVolumeTitle'
                        : 'statistics.volume24h',
                  ),
                  compactNumber(summary.volume),
                  AppStrings.text(
                    controller.isPartial.value
                        ? 'statistics.loadedVolume'
                        : 'statistics.globalVolume',
                  ),
                  true,
                ),
                _stat(
                  context,
                  AppStrings.text('statistics.trackedAssets'),
                  numberFormatCompact(summary.activeCoins),
                  AppStrings.text(
                    controller.isPartial.value
                        ? 'statistics.loadedCoins'
                        : 'statistics.activeCryptocurrencies',
                  ),
                  true,
                ),
                _stat(
                  context,
                  AppStrings.text('statistics.bitcoinDominance'),
                  '${(summary.dominance['btc'] ?? 0).toStringAsFixed(1)}%',
                  AppStrings.text(
                    controller.isPartial.value
                        ? 'statistics.shareLoadedMarketCap'
                        : 'statistics.shareMarketCap',
                  ),
                  true,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Card(
              color: Appcolors.cardFor(context),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.text(
                        controller.isPartial.value
                            ? 'statistics.loadedDominance'
                            : 'statistics.marketDominance',
                      ),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: Appcolors.primaryTextFor(context),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(height: 190, child: _dominance(summary.dominance)),
                    const SizedBox(height: 8),
                    Text(
                      AppStrings.text(
                        controller.isPartial.value
                            ? 'statistics.loadedDominanceLegend'
                            : 'statistics.dominanceLegend',
                        values: {
                          'eth': (summary.dominance['eth'] ?? 0)
                              .toStringAsFixed(1),
                          'other':
                              (100 -
                                      (summary.dominance['btc'] ?? 0) -
                                      (summary.dominance['eth'] ?? 0))
                                  .clamp(0, 100)
                                  .toStringAsFixed(1),
                        },
                      ),
                      style: TextStyle(
                        color: Appcolors.secondaryTextFor(context),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(2, 18, 2, 8),
              child: Text(
                AppStrings.text('statistics.trending'),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            if (controller.trending.isEmpty)
              SizedBox(
                height: 90,
                child: EmptyWidget(
                  message: AppStrings.text('statistics.trendingUnavailable'),
                ),
              ),
            ...controller.trending.map(
              (coin) => CoinTile(
                coin: coin,
                isSaved: Get.find<WatchlistController>().ids.contains(coin.id),
                onWatch: () => Get.find<WatchlistController>().toggle(coin.id),
                onTap: () => Get.to(() => CoinDetailScreen(coin: coin)),
              ),
            ),
          ],
        ),
      );
    });
  }

  static String numberFormatCompact(int value) =>
      value >= 1000 ? '${(value / 1000).toStringAsFixed(1)}K' : '$value';
  Widget _stat(
    BuildContext context,
    String title,
    String value,
    String caption,
    bool positive,
  ) => SizedBox(
    width: (MediaQuery.sizeOf(context).width - 42) / 2,
    child: Card(
      color: Appcolors.cardFor(context),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: Appcolors.secondaryTextFor(context),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Appcolors.primaryTextFor(context),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              caption,
              maxLines: 2,
              style: TextStyle(
                fontSize: 11,
                color: positive ? Appcolors.positive : Appcolors.negative,
              ),
            ),
          ],
        ),
      ),
    ),
  );
  Widget _dominance(Map<String, double> values) {
    final btc = values['btc'] ?? 0,
        eth = values['eth'] ?? 0,
        other = (100 - btc - eth).clamp(0, 100).toDouble();
    if (btc + eth == 0) {
      return Center(
        child: Text(AppStrings.text('statistics.dominanceUnavailable')),
      );
    }
    return PieChart(
      PieChartData(
        centerSpaceRadius: 48,
        sectionsSpace: 3,
        sections: [
          PieChartSectionData(
            value: btc,
            color: Appcolors.appTheme,
            title: 'BTC\n${btc.toStringAsFixed(1)}%',
            radius: 58,
            titleStyle: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          PieChartSectionData(
            value: eth,
            color: Appcolors.positive,
            title: 'ETH\n${eth.toStringAsFixed(1)}%',
            radius: 58,
            titleStyle: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
          PieChartSectionData(
            value: other,
            color: const Color(0xFFB3B7C5),
            title: AppStrings.text('statistics.other'),
            radius: 58,
            titleStyle: const TextStyle(color: Colors.white, fontSize: 10),
          ),
        ],
      ),
    );
  }
}
