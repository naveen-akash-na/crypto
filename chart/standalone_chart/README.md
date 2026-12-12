# Reusable Trading Chart

Standalone Flutter package in folder standalone_chart. It accepts OHLC candle
data, renders candlesticks, OHLC bars, line, or area charts, and includes
timeframe, type, indicator, and chart-settings bottom sheets. It does not rely
on the source app's services or theme classes.

## Example

    import 'package:reusable_trading_chart/reusable_trading_chart.dart';

    ReusableTradingChart(
      symbol: 'EURUSD',
      timeframe: selectedTimeframe,
      candles: candles.map((c) => ChartCandle(
        time: c.time, open: c.open, high: c.high,
        low: c.low, close: c.close,
      )).toList(),
      onTimeframeChanged: (value) {
        setState(() => selectedTimeframe = value);
        loadCandles(value);
      },
    )

Add the package as a local dependency in the other project's pubspec.yaml:

    dependencies:
      reusable_trading_chart:
        path: ../chart/standalone_chart

The parent supplies data. Timeframe and style changes are reported through
callbacks so the parent can request the appropriate candles or save settings.
The package includes SMA/EMA overlays, pinch zoom/pan, and theme-aware colors.
