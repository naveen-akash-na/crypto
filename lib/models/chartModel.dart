class ChartPoint {
  const ChartPoint(this.time, this.price);
  final DateTime time;
  final double price;
}

class PriceChart {
  const PriceChart(this.points);
  final List<ChartPoint> points;

  factory PriceChart.fromJson(Map<String, dynamic> json) {
    final raw = json['prices'];
    if (raw is! List) return const PriceChart([]);
    final points = <ChartPoint>[];
    for (final row in raw) {
      if (row is List && row.length >= 2 && row[0] is num && row[1] is num) {
        points.add(
          ChartPoint(
            DateTime.fromMillisecondsSinceEpoch((row[0] as num).toInt()),
            (row[1] as num).toDouble(),
          ),
        );
      }
    }
    return PriceChart(points);
  }
}

class OhlcCandle {
  const OhlcCandle({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
  });

  final DateTime time;
  final double open;
  final double high;
  final double low;
  final double close;

  factory OhlcCandle.fromJson(dynamic row) {
    if (row is! List || row.length < 5 || row.take(5).any((v) => v is! num)) {
      throw const FormatException('Invalid OHLC candle row.');
    }
    return OhlcCandle(
      time: DateTime.fromMillisecondsSinceEpoch((row[0] as num).toInt()),
      open: (row[1] as num).toDouble(),
      high: (row[2] as num).toDouble(),
      low: (row[3] as num).toDouble(),
      close: (row[4] as num).toDouble(),
    );
  }
}

List<OhlcCandle> parseOhlcCandles(dynamic value) {
  if (value is! List) return const [];
  final candles = <OhlcCandle>[];
  for (final row in value) {
    try {
      candles.add(OhlcCandle.fromJson(row));
    } on FormatException {
      continue;
    }
  }
  return candles;
}
