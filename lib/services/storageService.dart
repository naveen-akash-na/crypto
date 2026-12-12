import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const _watchlistKey = 'watchlist_coin_ids';
  Future<List<String>> loadWatchlist() async =>
      (await SharedPreferences.getInstance()).getStringList(_watchlistKey) ??
      [];
  Future<void> saveWatchlist(Iterable<String> ids) async =>
      (await SharedPreferences.getInstance()).setStringList(
        _watchlistKey,
        ids.toSet().toList(),
      );
}
