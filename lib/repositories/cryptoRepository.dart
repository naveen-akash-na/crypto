import '../models/chartModel.dart';
import '../models/coinModel.dart';
import '../models/marketModel.dart';
import '../services/apiService.dart';

class CryptoRepository {
  CryptoRepository(this.api);
  final ApiService api;

  Future<List<Coin>> coins({
    int page = 1,
    int limit = 50,
    List<String>? ids,
  }) async {
    final result = await api.get(
      '/api/coins',
      query: {
        if (ids != null && ids.isNotEmpty)
          'ids': ids.join(',')
        else ...{
          'page': page,
          'limit': limit,
        },
        'currency': 'usd',
      },
    );
    if (result is! List) return [];
    return result
        .whereType<Map>()
        .map((item) => Coin.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<Map<String, dynamic>> coinDetails(String id) async {
    final result = await api.get('/api/coins/$id');
    return result is Map ? Map<String, dynamic>.from(result) : {};
  }

  Future<PriceChart> chart(String id, int days) async {
    final result = await api.chart(id, days);
    return PriceChart.fromJson(
      result is Map ? Map<String, dynamic>.from(result) : {},
    );
  }

  Future<List<OhlcCandle>> ohlc(String id, int days, {String? interval, String? symbol}) async =>
      parseOhlcCandles(await api.ohlc(id, days, interval: interval, symbol: symbol));

  void cancelChart() => api.cancelChart();

  Future<MarketSummary> global() async {
    final result = await api.get('/api/market/global');
    return MarketSummary.fromJson(
      result is Map ? Map<String, dynamic>.from(result) : {},
    );
  }

  Future<List<Coin>> search(String query) async {
    final result = await api.get('/api/search', query: {'q': query});
    if (result is! Map || result['coins'] is! List) return [];
    final matches = (result['coins'] as List)
        .take(20)
        .whereType<Map>()
        .toList();
    final ids = matches.map((coin) => '${coin['id']}').toList();
    if (ids.isEmpty) return [];
    return coins(ids: ids);
  }

  Future<List<dynamic>> trending() async {
    final result = await api.get('/api/trending');
    return result is Map && result['coins'] is List
        ? result['coins'] as List
        : [];
  }
}
