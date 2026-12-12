class ChartCandle {
  const ChartCandle({
    required this.time,
    required this.open,
    required this.high,
    required this.low,
    required this.close,
    this.volume,
  });
  final DateTime time;
  final double open, high, low, close;
  final double? volume;
}

enum ChartStyle { candles, bars, line, area }

enum ChartStudy { sma, ema }
