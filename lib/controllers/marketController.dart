import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../constants/apiConstants.dart';
import '../models/coinModel.dart';
import '../repositories/cryptoRepository.dart';
import '../services/storageService.dart';

enum MarketFilter { all, gainers, losers }

enum MarketSort { rank, price, marketCap, volume, change }

class MarketController extends GetxController with WidgetsBindingObserver {
  MarketController(
    this.repository, {
    this.storage,
    this.autoLoad = true,
    this.enableRefresh = true,
  });
  final CryptoRepository repository;
  final StorageService? storage;
  final bool autoLoad;
  final bool enableRefresh;
  final coins = <Coin>[].obs;
  final visible = <Coin>[].obs;
  final loading = false.obs;
  final loadingMore = false.obs;
  final error = ''.obs;
  final serverOffline = false.obs;
  final query = ''.obs;
  final filter = MarketFilter.all.obs;
  final sort = MarketSort.rank.obs;
  final ascending = true.obs;
  final searchController = TextEditingController();
  Timer? _debounce;
  Timer? _refreshTimer;
  int page = 1;
  bool hasMore = true;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    if (enableRefresh) _startRefresh();
    if (autoLoad) unawaited(_restoreCacheAndLoad());
  }

  @override
  void onClose() {
    _debounce?.cancel();
    _refreshTimer?.cancel();
    searchController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && enableRefresh) {
      _startRefresh();
      if (coins.isNotEmpty) load(reset: true);
    } else if (enableRefresh) {
      _refreshTimer?.cancel();
      _refreshTimer = null;
    }
  }

  Future<void> _restoreCacheAndLoad() async {
    loading.value = true;
    try {
      final cached = await storage?.loadMarketCoins() ?? const <Coin>[];
      if (cached.isNotEmpty) {
        coins.assignAll(cached);
        _apply();
      }
    } catch (_) {
      // Ignore a damaged or unavailable local cache and try the server.
    } finally {
      loading.value = false;
    }
    await load(reset: true);
  }

  void _startRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(
      ApiConstants.marketRefresh,
      (_) => load(reset: true),
    );
  }

  void onSearch(String value) {
    query.value = value;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      if (value.trim().isEmpty) {
        _apply();
        return;
      }
      loading.value = true;
      try {
        visible.assignAll(await repository.search(value.trim()));
        serverOffline.value = false;
        error.value = '';
      } catch (e) {
        serverOffline.value = true;
        final term = value.trim().toLowerCase();
        visible.assignAll(
          coins.where((coin) =>
              coin.name.toLowerCase().contains(term) ||
              coin.symbol.toLowerCase().contains(term)).toList(),
        );
        error.value = '$e'.replaceFirst('Exception: ', '');
      } finally {
        loading.value = false;
      }
    });
    if (value.trim().isEmpty) _apply();
  }

  Future<void> load({bool reset = false}) async {
    if (loading.value || loadingMore.value) return;
    if (reset) {
      page = 1;
      hasMore = true;
    }
    if (!hasMore) return;
    if (page == 1) {
      loading.value = true;
    } else {
      loadingMore.value = true;
    }
    try {
      final response = await repository.coins(page: page);
      if (response.isEmpty) hasMore = false;
      if (page == 1) {
        coins.assignAll(response);
      } else {
        coins.addAll(response);
      }
      page++;
      error.value = '';
      serverOffline.value = false;
      _apply();
      try {
        await storage?.mergeMarketCoins(coins);
      } catch (_) {
        // Keep the live data if writing the offline snapshot fails.
      }
    } catch (e) {
      serverOffline.value = true;
      hasMore = false;
      error.value = '$e'.replaceFirst('Exception: ', '');
    } finally {
      loading.value = false;
      loadingMore.value = false;
    }
  }

  void setFilter(MarketFilter value) {
    filter.value = value;
    _apply();
  }

  void setSort(MarketSort value) {
    if (sort.value == value) {
      ascending.toggle();
    } else {
      sort.value = value;
      ascending.value = false;
    }
    _apply();
  }

  void _apply() {
    if (query.value.trim().isNotEmpty) return;
    var result = coins.toList();
    if (filter.value == MarketFilter.gainers) {
      result = result.where((coin) => coin.change24h > 0).toList();
    }
    if (filter.value == MarketFilter.losers) {
      result = result.where((coin) => coin.change24h < 0).toList();
    }
    int compare(num a, num b) =>
        ascending.value ? a.compareTo(b) : b.compareTo(a);
    result.sort(
      (a, b) => switch (sort.value) {
        MarketSort.rank => compare(a.rank ?? 999999, b.rank ?? 999999),
        MarketSort.price => compare(a.price, b.price),
        MarketSort.marketCap => compare(a.marketCap, b.marketCap),
        MarketSort.volume => compare(a.volume, b.volume),
        MarketSort.change => compare(a.change24h, b.change24h),
      },
    );
    visible.assignAll(result);
  }
}
