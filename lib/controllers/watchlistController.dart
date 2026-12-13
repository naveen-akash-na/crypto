import 'package:get/get.dart';

import '../models/coinModel.dart';
import '../repositories/cryptoRepository.dart';
import '../services/storageService.dart';

class WatchlistController extends GetxController {
  WatchlistController(this.storage, this.repository, {this.autoLoad = true});
  final StorageService storage;
  final CryptoRepository repository;
  final bool autoLoad;
  final ids = <String>[].obs;
  final coins = <Coin>[].obs;
  final loading = false.obs;
  final error = ''.obs;
  final serverOffline = false.obs;

  @override
  void onInit() {
    super.onInit();
    if (autoLoad) restore();
  }

  Future<void> restore() async {
    ids.assignAll(await storage.loadWatchlist());
    try {
      final cached = await storage.loadMarketCoins();
      coins.assignAll(cached.where((coin) => ids.contains(coin.id)));
    } catch (_) {
      // Continue with the saved IDs if the cached market snapshot is invalid.
    }
    await refreshCoins();
  }

  Future<void> toggle(String id) async {
    if (ids.contains(id)) {
      ids.remove(id);
      coins.removeWhere((coin) => coin.id == id);
    } else {
      ids.add(id);
    }
    await storage.saveWatchlist(ids);
    if (ids.isNotEmpty && !coins.any((coin) => coin.id == id)) {
      await refreshCoins();
    }
  }

  Future<void> refreshCoins() async {
    if (ids.isEmpty) {
      coins.clear();
      error.value = '';
      serverOffline.value = false;
      return;
    }
    loading.value = true;
    try {
      final response = await repository.coins(ids: ids.toList());
      coins.assignAll(response);
      serverOffline.value = false;
      error.value = '';
      try {
        await storage.mergeMarketCoins(response);
      } catch (_) {
        // Keep live watchlist data if local persistence fails.
      }
    } catch (e) {
      serverOffline.value = true;
      if (coins.isEmpty) {
        final cached = await storage.loadMarketCoins();
        coins.assignAll(cached.where((coin) => ids.contains(coin.id)));
      }
      error.value = '$e'.replaceFirst('Exception: ', '');
    } finally {
      loading.value = false;
    }
  }
}