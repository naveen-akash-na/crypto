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
      CoinDetailController(Get.find(), widget.coin.id),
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
        title: Text(widget.coin.name),
        actions: [
          Obx(
            () => IconButton(
              onPressed: () => saved.toggle(widget.coin.id),
              icon: Icon(
                saved.ids.contains(widget.coin.id)
                    ? Icons.bookmark
                    : Icons.bookmark_border,
                color: Appcolors.appTheme,
              ),
            ),
          ),
        ],
      ),
      body: Obx(() {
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
            padding: const EdgeInsets.all(16),
            children: [
              if (controller.error.value.isNotEmpty &&
                  controller.details.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: AppErrorWidget(
                    message: controller.error.value,
                    onRetry: controller.load,
                  ),
                ),
              Row(
                children: [
                  if (widget.coin.image.isNotEmpty)
                    ClipOval(
                      child: Image.network(
                        widget.coin.image,
                        width: 48,
                        height: 48,
                        errorBuilder: (_, _, _) => const CircleAvatar(
                          child: Icon(Icons.currency_bitcoin),
                        ),
                      ),
                    )
                  else
                    const CircleAvatar(child: Icon(Icons.currency_bitcoin)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.coin.name} (${widget.coin.symbol})',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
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
                            color: Appcolors.secondaryTextFor(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                priceText(price),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 32,
                ),
              ),
              Text(
                percentText(change),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: change >= 0 ? Appcolors.positive : Appcolors.negative,
                ),
              ),
              const SizedBox(height: 18),
              Card(
                color: Appcolors.cardFor(context),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 14, 12, 8),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 220,
                        child: controller.chartLoading.value
                            ? LoadingWidget(
                                label: AppStrings.text('common.loadingChart'),
                              )
                            : controller.chartError.value.isNotEmpty
                            ? AppErrorWidget(
                                message: controller.chartError.value,
                                onRetry: () =>
                                    controller.loadChart(controller.days.value),
                              )
                            : flutter.Material(
                                color: Appcolors.cardFor(context),
                                child: ReusableTradingChart(
                                  symbol: widget.coin.symbol,
                                  candles: controller.chartCandles,
                                  digits: widget.coin.price >= 1 ? 2 : 6,
                                  timeframe: _chartTimeframe(
                                    controller.days.value,
                                  ),
                                  settingsKey: 'coin_${widget.coin.id}',
                                  showToolbar: true,
                                  showDrawingToolbar: true,
                                ),
                              ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final range in {
                            1: AppStrings.text('chart.range1d'),
                            7: AppStrings.text('chart.range7d'),
                            30: AppStrings.text('chart.range1m'),
                            90: AppStrings.text('chart.range3m'),
                            365: AppStrings.text('chart.range1y'),
                          }.entries)
                            ChoiceChip(
                              label: Text(range.value),
                              selected: controller.days.value == range.key,
                              onSelected: (_) =>
                                  controller.loadChart(range.key),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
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
              const SizedBox(height: 14),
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
    );
  }

  Widget _section(String title, List<Widget> children) => Card(
    color: Appcolors.cardFor(context),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    ),
  );
  Widget _row(String title, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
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
            style: const TextStyle(fontWeight: FontWeight.w600),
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
      _currency(value) == null ? '—' : priceText(_currency(value)!);
  String _supply(dynamic value, String symbol) =>
      value is num ? '${compactNumber(value, prefix: '')} $symbol' : '—';
  String _plainText(String text) => text
      .replaceAll(RegExp(r'<[^>]*>'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  String _chartTimeframe(int rangeDays) => switch (rangeDays) {
    1 => '30m',
    7 => '4H',
    30 => '1D',
    90 => '1W',
    _ => '1M',
  };
}
