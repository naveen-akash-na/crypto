import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/coinModel.dart';

class StorageService {
  static const _watchlistKey = 'watchlist_coin_ids';
  static const _marketCoinsKey = 'market_coin_snapshot_v1';

  Future<List<String>> loadWatchlist() async =>
      (await SharedPreferences.getInstance()).getStringList(_watchlistKey) ??
      [];

  Future<void> saveWatchlist(Iterable<String> ids) async =>
      (await SharedPreferences.getInstance()).setStringList(
        _watchlistKey,
        ids.toSet().toList(),
      );

  Future<List<Coin>> loadMarketCoins() async {
    final raw = (await SharedPreferences.getInstance())
        .getString(_marketCoinsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((row) => Coin.fromJson(Map<String, dynamic>.from(row)))
          .where((coin) => coin.id.isNotEmpty)
          .toList(growable: false);
    } catch (_) {
      return [];
    }
  }

  Future<void> mergeMarketCoins(Iterable<Coin> coins) async {
    final existing = await loadMarketCoins();
    final merged = <String, Coin>{};
    for (final coin in coins) {
      if (coin.id.isNotEmpty) merged[coin.id] = coin;
    }
    for (final coin in existing) {
      merged.putIfAbsent(coin.id, () => coin);
    }
    final snapshot = merged.values.take(250).map((coin) => coin.toJson()).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_marketCoinsKey, jsonEncode(snapshot));
  }
}