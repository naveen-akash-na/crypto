import 'dart:math' as math;

class ChartBar {
  const ChartBar(this.time, this.open, this.high, this.low, this.close,
      {this.volume});
  final DateTime time;
  final double open, high, low, close;
  final double? volume;
  ChartBar update(double price) =>
      ChartBar(time, open, math.max(high, price), math.min(low, price), price,
          volume: volume);
}

class ChartDrawing {
  const ChartDrawing(this.kind, this.t1, this.p1, this.t2, this.p2,
      {this.text = ''});
  final String kind, text;
  final int t1, t2;
  final double p1, p2;
  Map<String, dynamic> toJson() =>
      {'k': kind, 't1': t1, 'p1': p1, 't2': t2, 'p2': p2, 'text': text};
  factory ChartDrawing.fromJson(Map<String, dynamic> j) => ChartDrawing(
      j['k'] as String,
      j['t1'] as int,
      (j['p1'] as num).toDouble(),
      j['t2'] as int,
      (j['p2'] as num).toDouble(),
      text: j['text'] as String? ?? '');
}
