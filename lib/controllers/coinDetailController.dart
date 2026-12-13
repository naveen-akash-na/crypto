import 'package:get/get.dart';
import 'package:reusable_trading_chart/reusable_trading_chart.dart';

import '../models/chartModel.dart';
import '../repositories/cryptoRepository.dart';
import '../utils/appStrings.dart';

class CoinDetailController extends GetxController {
  CoinDetailController(this.repository, this.coinId, this.symbol);
  final CryptoRepository repository;
  final String coinId, symbol;
  String? _activeInterval;
  final details = <String, dynamic>{}.obs;
  final candles = <OhlcCandle>[].obs;
  final fallbackChart = const PriceChart([]).obs;
  final showingLineChart = false.obs;
  List<ChartCandle> chartCandles = const [];
  final loading = true.obs;
  final chartLoading = false.obs;
  final error = ''.obs;
  final chartError = ''.obs;
  final days = 7.obs;
  final chartTimeframe = '4H'.obs;
  int _chartRequest = 0;

  @override
  void onInit() {
    super.onInit();
    load();
  }

  @override
  void onClose() {
    _chartRequest++;
    repository.cancelChart();
    super.onClose();
  }

  Future<void> load() async {
    loading.value = true;
    try {
      details.assignAll(await repository.coinDetails(coinId));
      error.value = '';
    } catch (e) {
      error.value = '$e'.replaceFirst('Exception: ', '');
    } finally {
      loading.value = false;
    }
    await loadTimeframe(chartTimeframe.value);
  }

  Future<void> loadTimeframe(String timeframe) {
    final range = switch (timeframe) {
      '1m' || '5m' || '15m' || '1H' => 1,
      '4H' || '1W' => 7,
      '1M' => 30,
      '1Y' => 365,
      _ => 7,
    };
    chartTimeframe.value = timeframe;
    _activeInterval = switch (timeframe) {
      '1H' => '1h',
      '4H' => '4h',
      '1W' => '1w',
      '1Y' => '1M',
      _ => timeframe,
    };
    return loadChart(range);
  }

  Future<void> loadChart(int range) async {
    final request = ++_chartRequest;
    days.value = range;
    chartLoading.value = true;
    try {
      final response = await repository.ohlc(coinId, range, interval: _activeInterval, symbol: symbol);
      if (request != _chartRequest) return;
      if (response.length < 2) {
        try {
          final historical = await repository.chart(coinId, range);
          if (request != _chartRequest) return;
          if (historical.points.length > 1) {
            fallbackChart.value = historical;
            chartCandles = historical.points
                .map(
                  (point) => ChartCandle(
                    time: point.time,
                    open: point.price,
                    high: point.price,
                    low: point.price,
                    close: point.price,
                  ),
                )
                .toList(growable: false);
            showingLineChart.value = false;
            candles.assignAll(response);
            chartError.value = '';
            return;
          }
        } catch (_) {
          // Fall through to the available candles or the existing empty state.
        }
      }
      showingLineChart.value = false;
      candles.assignAll(response);
      chartCandles = response
          .map(
            (candle) => ChartCandle(
              time: candle.time,
              open: candle.open,
              high: candle.high,
              low: candle.low,
              close: candle.close,
            ),
          )
          .toList(growable: false);
      chartError.value = '';
      if (response.isEmpty) {
        chartError.value = AppStrings.text('coin.noCandleData');
      }
    } catch (e) {
      if (request == _chartRequest && !e.toString().contains('cancel')) {
        chartError.value = '$e'.replaceFirst('Exception: ', '');
      }
    } finally {
      if (request == _chartRequest) chartLoading.value = false;
    }
  }
}
