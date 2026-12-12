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

  @override
  void onInit() {
    super.onInit();
    if (autoLoad) restore();
  }

  Future<void> restore() async {
    ids.assignAll(await storage.loadWatchlist());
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
      return;
    }
    loading.value = true;
    try {
      coins.assignAll(await repository.coins(ids: ids.toList()));
      error.value = '';
    } catch (e) {
      error.value = '$e'.replaceFirst('Exception: ', '');
    } finally {
      loading.value = false;
    }
  }
}
