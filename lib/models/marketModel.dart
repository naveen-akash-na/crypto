class MarketSummary {
  const MarketSummary({
    this.marketCap = 0,
    this.volume = 0,
    this.change = 0,
    this.activeCoins = 0,
    this.dominance = const {},
  });

  final double marketCap;
  final double volume;
  final double change;
  final int activeCoins;
  final Map<String, double> dominance;

  factory MarketSummary.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map ? json['data'] as Map : json;
    final cap = data['total_market_cap'];
    final volume = data['total_volume'];
    final dominance = data['market_cap_percentage'];
    final change = data['market_cap_change_percentage_24h_usd'];
    return MarketSummary(
      marketCap: cap is Map && cap['usd'] is num
          ? (cap['usd'] as num).toDouble()
          : 0,
      volume: volume is Map && volume['usd'] is num
          ? (volume['usd'] as num).toDouble()
          : 0,
      change: change is num ? change.toDouble() : 0,
      activeCoins: data['active_cryptocurrencies'] is num
          ? (data['active_cryptocurrencies'] as num).toInt()
          : 0,
      dominance: dominance is Map
          ? dominance.map(
              (key, value) =>
                  MapEntry('$key', value is num ? value.toDouble() : 0),
            )
          : const {},
    );
  }
}
