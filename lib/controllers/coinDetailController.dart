import 'package:get/get.dart';
import 'package:reusable_trading_chart/reusable_trading_chart.dart';

import '../models/chartModel.dart';
import '../repositories/cryptoRepository.dart';
import '../utils/appStrings.dart';

class CoinDetailController extends GetxController {
  CoinDetailController(this.repository, this.coinId);
  final CryptoRepository repository;
  final String coinId;
  final details = <String, dynamic>{}.obs;
  final candles = <OhlcCandle>[].obs;
  List<ChartCandle> chartCandles = const [];
  final loading = true.obs;
  final chartLoading = false.obs;
  final error = ''.obs;
  final chartError = ''.obs;
  final days = 7.obs;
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
    await loadChart(days.value);
  }

  Future<void> loadChart(int range) async {
    final request = ++_chartRequest;
    days.value = range;
    chartLoading.value = true;
    try {
      final response = await repository.ohlc(coinId, range);
      if (request != _chartRequest) return;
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
