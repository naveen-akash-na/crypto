class CoinDetail {
  const CoinDetail({
    required this.id,
    required this.description,
    required this.marketData,
  });
  final String id;
  final String description;
  final Map<String, dynamic> marketData;

  factory CoinDetail.fromJson(Map<String, dynamic> json) => CoinDetail(
    id: '${json['id'] ?? ''}',
    description:
        '${(json['description'] is Map ? json['description']['en'] : '') ?? ''}',
    marketData: json['market_data'] is Map
        ? Map<String, dynamic>.from(json['market_data'])
        : const {},
  );
}
