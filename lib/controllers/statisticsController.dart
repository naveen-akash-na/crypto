import 'package:get/get.dart';

import '../models/coinModel.dart';
import '../models/marketModel.dart';
import 'marketController.dart';
import '../repositories/cryptoRepository.dart';

class StatisticsController extends GetxController {
  StatisticsController(this.repository, {this.autoLoad = true});
  final CryptoRepository repository;
  final bool autoLoad;
  final summary = const MarketSummary().obs;
  final trending = <Coin>[].obs;
  final loading = false.obs;
  final error = ''.obs;
  final isPartial = false.obs;
  @override
  void onInit() {
    super.onInit();
    if (autoLoad) load();
  }

  Future<void> load() async {
    loading.value = true;
    var loadError = '';
    isPartial.value = false;
    try {
      summary.value = await repository.global();
    } catch (e) {
      loadError = '$e'.replaceFirst('Exception: ', '');
      var availableCoins = Get.find<MarketController>().coins.toList();
      if (availableCoins.isEmpty) {
        try {
          availableCoins = await repository.coins();
        } catch (_) {
          // Keep the global data error and show the retry state if no cached
          // market snapshot is available.
        }
      }
      if (availableCoins.isNotEmpty) {
        summary.value = _summaryFromCoins(availableCoins);
        isPartial.value = true;
      }
    }

    try {
      final rawTrending = await repository.trending();
      final ids = rawTrending
          .map(
            (item) => item is Map && item['item'] is Map
                ? '${item['item']['id']}'
                : '',
          )
          .where((id) => id.isNotEmpty)
          .take(10)
          .toList();
      if (ids.isNotEmpty) {
        trending.assignAll(await repository.coins(ids: ids));
      } else {
        trending.clear();
      }
    } catch (e) {
      if (loadError.isEmpty) {
        loadError = '$e'.replaceFirst('Exception: ', '');
      }
    } finally {
      error.value = loadError;
      loading.value = false;
    }
  }

  MarketSummary _summaryFromCoins(List<Coin> coins) {
    final marketCap = coins.fold<double>(0, (total, coin) => total + coin.marketCap);
    final volume = coins.fold<double>(0, (total, coin) => total + coin.volume);
    final weightedChange = marketCap == 0
        ? 0.0
        : coins.fold<double>(
                0,
                (total, coin) => total + coin.marketCap * coin.change24h,
              ) /
              marketCap;
    final btcCap = coins
        .where((coin) => coin.id == 'bitcoin')
        .fold<double>(0, (total, coin) => total + coin.marketCap);
    final ethCap = coins
        .where((coin) => coin.id == 'ethereum')
        .fold<double>(0, (total, coin) => total + coin.marketCap);
    double share(double cap) => marketCap == 0 ? 0 : cap / marketCap * 100;

    return MarketSummary(
      marketCap: marketCap,
      volume: volume,
      change: weightedChange,
      activeCoins: coins.length,
      dominance: {'btc': share(btcCap), 'eth': share(ethCap)},
    );
  }
}
