class Coin {
  const Coin({
    required this.id,
    required this.name,
    required this.symbol,
    this.image = '',
    this.rank,
    this.price = 0,
    this.change24h = 0,
    this.marketCap = 0,
    this.volume = 0,
    this.sparkline = const [],
  });

  final String id;
  final String name;
  final String symbol;
  final String image;
  final int? rank;
  final double price;
  final double change24h;
  final double marketCap;
  final double volume;
  final List<double> sparkline;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'symbol': symbol,
    'image': image,
    'market_cap_rank': rank,
    'current_price': price,
    'price_change_percentage_24h': change24h,
    'market_cap': marketCap,
    'total_volume': volume,
    'sparkline_in_7d': {'price': sparkline},
  };
  factory Coin.fromJson(Map<String, dynamic> json) {
    double number(Object? value) => value is num ? value.toDouble() : 0;
    final spark = json['sparkline_in_7d'];
    final prices = spark is Map ? spark['price'] : null;
    return Coin(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? 'Unknown'}',
      symbol: '${json['symbol'] ?? ''}'.toUpperCase(),
      image: '${json['image'] ?? ''}',
      rank: json['market_cap_rank'] is num
          ? (json['market_cap_rank'] as num).toInt()
          : null,
      price: number(json['current_price']),
      change24h: number(json['price_change_percentage_24h']),
      marketCap: number(json['market_cap']),
      volume: number(json['total_volume']),
      sparkline: prices is List
          ? prices.whereType<num>().map((e) => e.toDouble()).toList()
          : const [],
    );
  }
}
