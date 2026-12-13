import 'package:material_ui/material_ui.dart';
// The bundled chart uses Flutter Material ink widgets.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter;
import 'package:get/get.dart';
import 'package:reusable_trading_chart/reusable_trading_chart.dart';

import '../../colors/appColors.dart';
import '../../controllers/coinDetailController.dart';
import '../../controllers/watchlistController.dart';
import '../../displaySize/size.dart';
import '../../models/coinModel.dart';
import '../../utils/numberFormatter.dart';
import '../../widgets/errorWidget.dart';
import '../../widgets/loadingWidget.dart';
import '../../widgets/priceChart.dart';
import '../../models/coinDetailModel.dart';
import '../../utils/appStrings.dart';

class CoinDetailScreen extends StatefulWidget {
  const CoinDetailScreen({super.key, required this.coin});
  final Coin coin;
  @override
  State<CoinDetailScreen> createState() => _CoinDetailScreenState();
}

class _CoinDetailScreenState extends State<CoinDetailScreen> {
  late final CoinDetailController controller;
  final saved = Get.find<WatchlistController>();
  @override
  void initState() {
    super.initState();
    controller = Get.put(
      CoinDetailController(Get.find(), widget.coin.id, widget.coin.symbol),
      tag: widget.coin.id,
    );
  }

  @override
  void dispose() {
    Get.delete<CoinDetailController>(tag: widget.coin.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    return Scaffold(
      backgroundColor: Appcolors.backgroundFor(context),
      appBar: AppBar(
        backgroundColor: Appcolors.background,
        foregroundColor: Appcolors.primaryText,
        title:  Row(
          mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    if (widget.coin.image.isNotEmpty)
                      ClipOval(
                        child: Image.network(
                          widget.coin.image,
                          width: SizeConfig.ui(38),
                          height: SizeConfig.ui(38),
                          errorBuilder: (_, _, _) => CircleAvatar(
                            radius: SizeConfig.ui(20),
                            child: Icon(
                              Icons.currency_bitcoin,
                              size: SizeConfig.icon(24),
                            ),
                          ),
                        ),
                      )
                    else
                      CircleAvatar(
                        radius: SizeConfig.ui(20),
                        child: Icon(
                          Icons.currency_bitcoin,
                          size: SizeConfig.icon(24),
                        ),
                      ),
                    SizedBox(width: SizeConfig.spacing(12)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${widget.coin.name} (${widget.coin.symbol})',
                            style: TextStyle(
                              fontSize: SizeConfig.font(14),
                              fontWeight: FontWeight.w600,
                              color: Appcolors.primaryTextFor(context),
                            ),
                          ),
                          Text(
                            widget.coin.rank == null
                                ? AppStrings.text('coin.cryptocurrency')
                                : AppStrings.text(
                                    'coin.marketRank',
                                    values: {'rank': widget.coin.rank},
                                  ),
                            style: TextStyle(
                              fontSize: SizeConfig.font(13),
                              fontWeight: FontWeight.w600,
                              color: Appcolors.secondaryTextFor(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
                ,
        actions: [
          Obx(
            () => IconButton(
              onPressed: () => saved.toggle(widget.coin.id),
              icon: Icon(
                saved.ids.contains(widget.coin.id)
                    ? Icons.bookmark
                    : Icons.bookmark_border,
                size: SizeConfig.icon(24),
                color: Appcolors.appTheme,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Obx(() {
          if (controller.loading.value && controller.details.isEmpty) {
            return const LoadingWidget();
          }
          final detail = CoinDetail.fromJson(controller.details);
          final market = detail.marketData;
          final price = _currency(market['current_price']) ?? widget.coin.price;
          final change =
              _number(market['price_change_percentage_24h']) ??
              widget.coin.change24h;
          return RefreshIndicator(
            onRefresh: controller.load,
            child: ListView(
              padding: EdgeInsets.all(SizeConfig.spacing(5)),
              children: [
                if (controller.error.value.isNotEmpty &&
                    controller.details.isEmpty)
                  Padding(
                    padding: EdgeInsets.only(bottom: SizeConfig.spacing(12)),
                    child: AppErrorWidget(
                      message: controller.error.value,
                      onRetry: controller.load,
                    ),
                  ),
                Container(
                  padding: EdgeInsets.symmetric(vertical: SizeConfig.spacing(15)),
                  child: Column(
                    children: [
                      Text(
                        textAlign: TextAlign.center,
                        priceText(price),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: SizeConfig.font(23),
                          color: Appcolors.primaryTextFor(context),
                        ),
                      ),
                      Text(
                  textAlign: TextAlign.center,
                  percentText(change),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: change >= 0
                        ? Appcolors.positive
                        : Appcolors.negative,
                  ),
                ),
                    ],
                  ),
                ),
                Card(
                  color: Appcolors.cardFor(context),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      SizeConfig.spacing(5),
                      SizeConfig.spacing(5),
                      SizeConfig.spacing(5),
                      SizeConfig.spacing(5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: SizeConfig.widgetHeight(350),
                          child: controller.chartLoading.value
                              ? LoadingWidget(
                                  label: AppStrings.text('common.loadingChart'),
                                )
                              : controller.showingLineChart.value
                              ? PriceChartWidget(
                                  chart: controller.fallbackChart.value,
                                )
                              : controller.chartError.value.isNotEmpty
                              ? AppErrorWidget(
                                  message: controller.chartError.value,
                                  onRetry: () => controller.loadChart(
                                    controller.days.value,
                                  ),
                                )
                              : flutter.Material(
                                  color: Appcolors.cardFor(context),
                                  child: ReusableTradingChart(
                                    settings: const {'chartType': 'area'},
                                    symbol: widget.coin.symbol,
                                    currentPrice: price,
                                    candles: controller.chartCandles,
                                    digits: price >= 1 ? 2 : 6,
                                    timeframe: controller.chartTimeframe.value,
                                    onTimeframeChanged: (value) {
                                      controller.loadTimeframe(value);
                                    },
                                    settingsKey: 'coin_${widget.coin.id}',
                                    showToolbar: true,
                                    showDrawingToolbar: false,
                                    settingsAccentColor: Appcolors.appTheme,
                                  ),
                                ),
                        ),
                       ],
                    ),
                  ),
                ),
                _section(AppStrings.text('coin.marketData'), [
                  _row(
                    AppStrings.text('coin.marketCap'),
                    _currencyText(market['market_cap']),
                  ),
                  _row(
                    AppStrings.text('coin.volume24h'),
                    _currencyText(market['total_volume']),
                  ),
                  _row(
                    AppStrings.text('coin.circulatingSupply'),
                    _supply(market['circulating_supply'], widget.coin.symbol),
                  ),
                  _row(
                    AppStrings.text('coin.totalSupply'),
                    _supply(market['total_supply'], widget.coin.symbol),
                  ),
                  _row(
                    AppStrings.text('coin.maximumSupply'),
                    _supply(market['max_supply'], widget.coin.symbol),
                  ),
                  _row(
                    AppStrings.text('coin.highLow24h'),
                    '${_currencyText(market['high_24h'])} / ${_currencyText(market['low_24h'])}',
                  ),
                  _row(
                    AppStrings.text('coin.allTimeHigh'),
                    _currencyText(market['ath']),
                  ),
                  _row(
                    AppStrings.text('coin.allTimeLow'),
                    _currencyText(market['atl']),
                  ),
                ]),
                _section(
                  AppStrings.text(
                    'coin.about',
                    values: {'name': widget.coin.name},
                  ),
                  [
                    Text(
                      _plainText(detail.description).isEmpty
                          ? AppStrings.text('coin.noDescription')
                          : _plainText(detail.description),
                      style: TextStyle(
                        height: 1.45,
                        color: Appcolors.secondaryTextFor(context),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) => Card(
    color: Appcolors.cardFor(context),
    child: Padding(
      padding: EdgeInsets.all(SizeConfig.spacing(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: SizeConfig.font(17),
              color: Appcolors.primaryTextFor(context),
            ),
          ),
          SizedBox(height: SizeConfig.spacing(14)),
          ...children,
        ],
      ),
    ),
  );
  Widget _row(String title, String value) => Padding(
    padding: EdgeInsets.symmetric(vertical: SizeConfig.spacing(7)),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(color: Appcolors.secondaryTextFor(context)),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Appcolors.primaryTextFor(context),
            ),
          ),
        ),
      ],
    ),
  );
  double? _number(dynamic value) => value is num ? value.toDouble() : null;
  double? _currency(dynamic value) => value is Map && value['usd'] is num
      ? (value['usd'] as num).toDouble()
      : null;
  String _currencyText(dynamic value) =>
      _currency(value) == null ? 'ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â' : priceText(_currency(value)!);
  String _supply(dynamic value, String symbol) =>
      value is num ? '${compactNumber(value, prefix: '')} $symbol' : 'ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â';
  String _plainText(String text) => text
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

}
