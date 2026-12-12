/// Only resolutions advertised by the existing MT4 datafeed are sent to the server.
/// Weekly candles are aggregated from daily history; the direct W response
/// is not reliable in the native chart.
class ChartInterval {
  const ChartInterval(this.label, this.source, this.minutes,
      {this.months = 0, this.weeks = 0});
  final String label, source;
  final int minutes, months, weeks;
  static const all = <ChartInterval>[
    ChartInterval('1m', '1', 1),
    ChartInterval('2m', '1', 2),
    ChartInterval('3m', '1', 3),
    ChartInterval('4m', '1', 4),
    ChartInterval('5m', '5', 5),
    ChartInterval('6m', '1', 6),
    ChartInterval('10m', '5', 10),
    ChartInterval('12m', '1', 12),
    ChartInterval('15m', '15', 15),
    ChartInterval('20m', '5', 20),
    ChartInterval('30m', '30', 30),
    ChartInterval('45m', '15', 45),
    ChartInterval('1H', '60', 60),
    ChartInterval('2H', '60', 120),
    ChartInterval('3H', '60', 180),
    ChartInterval('4H', '240', 240),
    ChartInterval('6H', '60', 360),
    ChartInterval('8H', '240', 480),
    ChartInterval('12H', '240', 720),
    ChartInterval('1D', 'D', 1440),
    ChartInterval('2D', 'D', 2880),
    ChartInterval('3D', 'D', 4320),
    ChartInterval('1W', 'D', 10080, weeks: 1),
    ChartInterval('2W', 'D', 20160, weeks: 2),
    ChartInterval('1M', 'M', 43200, months: 1),
    ChartInterval('3M', 'M', 129600, months: 3),
    ChartInterval('6M', 'M', 259200, months: 6),
    ChartInterval('1Y', 'M', 525600, months: 12),
  ];
  static ChartInterval of(String label) =>
      all.firstWhere((x) => x.label == label, orElse: () => all[8]);
  static ChartInterval base(String source) => all.firstWhere((x) =>
      x.source == source &&
      (x.label == '1m' ||
          x.label == '5m' ||
          x.label == '15m' ||
          x.label == '30m' ||
          x.label == '1H' ||
          x.label == '4H' ||
          x.label == '1D' ||
          x.label == '1M'));
  // Limit initial history to manageable windows; older history is paginated.
  int get historySeconds =>
      86400 *
      (switch (source) {
        '1' => 4,
        '5' => 14,
        '15' => 30,
        '30' => 60,
        '60' => 90,
        '240' => 240,
        'D' => 740,
        'M' => 4380,
        _ => 14,
      });
  // Preserve the broker's timestamp phase from an observed base candle. Calendar
  // alignment assumes the feed timestamps encode the broker's trading clock.
  DateTime bucket(DateTime time, DateTime? anchor) {
    final t = time.toUtc();
    final a = anchor?.toUtc();
    final shift = a == null ? 0 : a.hour * 3600 + a.minute * 60 + a.second;
    if (months > 0) {
      final adjusted = t.subtract(Duration(seconds: shift));
      final m = ((adjusted.month - 1) ~/ months) * months + 1;
      return DateTime.utc(adjusted.year, m).add(Duration(seconds: shift));
    }
    if (weeks > 0) {
      // The source is daily now: the first available bar may be a Tuesday
      // or another weekday. Keep every weekly bucket Monday-aligned instead
      // of anchoring it to that first day's weekday. Preserve the feed's
      // observed daily timestamp phase (normally 00:00 UTC).
      final origin = DateTime.utc(1970, 1, 5).add(Duration(seconds: shift));
      final span = weeks * 604800;
      final delta = t.difference(origin).inSeconds;
      return origin.add(Duration(seconds: (delta / span).floor() * span));
    }
    final span = minutes * 60;
    final baseSpan = source == 'D'
        ? 86400
        : source == 'W'
            ? 604800
            : int.tryParse(source) != null
                ? int.parse(source) * 60
                : span;
    final phase = a == null ? 0 : a.millisecondsSinceEpoch ~/ 1000 % baseSpan;
    final sec = t.millisecondsSinceEpoch ~/ 1000;
    return DateTime.fromMillisecondsSinceEpoch(
        (((sec - phase) / span).floor() * span + phase) * 1000,
        isUtc: true);
  }
}

const chartTypes = <String, String>{
  'candles': 'Candlestick',
  'hollow': 'Hollow candles',
  'bars': 'OHLC bars',
  'heikin': 'Heikin Ashi',
  'line': 'Line',
  'markers': 'Line with markers',
  'step': 'Step line',
  'area': 'Area',
  'hlc': 'HLC area',
  'baseline': 'Baseline',
  'highlow': 'High-low',
  'columns': 'Price change columns',
  'renko': 'Renko (close based)',
  'break': 'Line break (close based)',
  'kagi': 'Kagi (close based)',
  'point': 'Point & figure (close based)',
};
// Match the series color settings to the colors actually used by the painter.
// Non-directional charts have their own line and fill controls below.
typedef ChartDirectionalColorLabels = ({
  String upKey,
  String upLabel,
  String downKey,
  String downLabel,
});

ChartDirectionalColorLabels? chartDirectionalColorLabels(String type) =>
    switch (type) {
      'candles' || 'hollow' || 'heikin' => (
          upKey: 'upCandleColor',
          upLabel: 'Up candle color',
          downKey: 'downCandleColor',
          downLabel: 'Down candle color',
        ),
      'bars' || 'highlow' => (
          upKey: 'upBarColor',
          upLabel: 'Up bar color',
          downKey: 'downBarColor',
          downLabel: 'Down bar color',
        ),
      'columns' => (
          upKey: 'positiveColumnColor',
          upLabel: 'Positive column color',
          downKey: 'negativeColumnColor',
          downLabel: 'Negative column color',
        ),
      'renko' || 'break' => (
          upKey: 'upBrickColor',
          upLabel: 'Up block color',
          downKey: 'downBrickColor',
          downLabel: 'Down block color',
        ),
      'kagi' => (
          upKey: 'risingLineColor',
          upLabel: 'Rising line color',
          downKey: 'fallingLineColor',
          downLabel: 'Falling line color',
        ),
      'point' => (
          upKey: 'pointXColor',
          upLabel: 'X color',
          downKey: 'pointOColor',
          downLabel: 'O color',
        ),
      'baseline' => (
          upKey: 'aboveBaselineColor',
          upLabel: 'Above baseline fill',
          downKey: 'belowBaselineColor',
          downLabel: 'Below baseline fill',
        ),
      _ => null,
    };

const chartSeriesColorDefaults = <String, Object>{
  'seriesColor': 'auto',
  'areaFillColor': 'auto',
  'hlcHighColor': 'auto',
  'hlcLowColor': 'auto',
};

const chartAppearanceKeys = <String>{
  'chartType',
  'candleUpColor',
  'candleDownColor',
  'seriesColor',
  'areaFillColor',
  'hlcHighColor',
  'hlcLowColor',
};

const chartUpColors = <String, String>{
  '#009534': 'Green',
  '#26a69a': 'Teal',
  '#2962ff': 'Blue',
  '#ff9800': 'Orange',
};
const chartDownColors = <String, String>{
  '#F5282F': 'Red',
  '#ef5350': 'Coral',
  '#ab47bc': 'Purple',
  '#2962ff': 'Blue',
};
const chartSeriesColors = <String, String>{
  'auto': 'Automatic',
  ...chartUpColors,
  '#F5282F': 'Red',
  '#ef5350': 'Coral',
  '#ab47bc': 'Purple',
  '#607d8b': 'Grey',
  '#000000': 'Black',
  '#ffffff': 'White',
};

// Exclude the series color that blends into the current app theme.
bool chartColorAllowed(String color, {required bool darkMode}) =>
    color.toLowerCase() != (darkMode ? '#000000' : '#ffffff');

Object? chartColorForTheme(Object? color, {required bool darkMode}) =>
    color is String && !chartColorAllowed(color, darkMode: darkMode)
        ? 'auto'
        : color;

typedef ChartColorControl = ({
  String setting,
  String labelKey,
  String label,
  Map<String, String> colors,
});

// Missing or hidden selections use the same automatic/default color as the painter.
String chartSelectedColor(ChartColorControl control, Object? value) =>
    value is String && control.colors.containsKey(value)
        ? value
        : control.colors.keys.first;

/// Every chart exposes only controls for colors its renderer uses.
List<ChartColorControl> chartColorControls(String type,
    {required bool darkMode}) {
  final directional = chartDirectionalColorLabels(type);
  final seriesColors = <String, String>{
    for (final entry in chartSeriesColors.entries)
      if (chartColorAllowed(entry.key, darkMode: darkMode))
        entry.key: entry.value,
  };
  return [
    if (const {'line', 'markers', 'step', 'area', 'hlc', 'baseline'}
        .contains(type))
      (
        setting: 'seriesColor',
        labelKey: type == 'hlc' ? 'closeLineColor' : 'chartLineColor',
        label: type == 'hlc' ? 'Close line color' : 'Line color',
        colors: seriesColors
      ),
    if (const {'area', 'hlc'}.contains(type))
      (
        setting: 'areaFillColor',
        labelKey: 'areaFillColor',
        label: 'Area fill color',
        colors: seriesColors
      ),
    if (type == 'hlc') ...[
      (
        setting: 'hlcHighColor',
        labelKey: 'highLineColor',
        label: 'High line color',
        colors: seriesColors
      ),
      (
        setting: 'hlcLowColor',
        labelKey: 'lowLineColor',
        label: 'Low line color',
        colors: seriesColors
      ),
    ],
    if (directional != null) ...[
      (
        setting: 'candleUpColor',
        labelKey: directional.upKey,
        label: directional.upLabel,
        colors: chartUpColors
      ),
      (
        setting: 'candleDownColor',
        labelKey: directional.downKey,
        label: directional.downLabel,
        colors: chartDownColors
      ),
    ],
  ];
}

const chartDefaults = <String, Object>{
  ...chartSeriesColorDefaults,
  'chartType': 'candles',
  'volumeCount': 0,
  'grid': true,
  'priceScale': true,
  'priceLine': true,
  'lastPrice': true,
  'seriesTitle': false,
  'ohlc': true,
  'barChange': true,
  'symbolLabels': false,
  'studyValues': true,
  'studyLabels': true,
  'bidAskLabels': false,
  'highLowLabels': false,
  'showOrders': false,
  'showPositions': false,
  'showSLTP': false,
  'candleUpColor': '#009534',
  'candleDownColor': '#F5282F',
  'timezone': 'exchange',
  'scale': 'linear',
  'invert': false,
  'background': 'auto',
  'countdown': false,
  'crosshair': true,
  'brickSize': 0.0,
  'reversal': 3,
  'lineBreak': 3,
};
