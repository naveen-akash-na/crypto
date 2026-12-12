import 'package:flutter/material.dart';
import '../charts/chart_data.dart';
import '../charts/chart_host.dart';
import '../charts/chart_models.dart';
import '../charts/trading_chart.dart';
import '../screens/charts/chart_indicator_selection.dart';
import '../styles/Colors.dart';
import '../styles/size.dart';

/// Candle data accepted by [ReusableTradingChart].
@immutable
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

  ChartBar toChartBar() =>
      ChartBar(time, open, high, low, close, volume: volume);
}

/// Full-featured wrapper around the reference chart engine. The host supplies
/// OHLC candles and handles timeframe history requests through callbacks.
class ReusableTradingChart extends StatefulWidget {
  const ReusableTradingChart({
    super.key,
    required this.symbol,
    required this.candles,
    this.digits = 5,
    this.timeframe = '15m',
    this.currentPrice,
    this.indicators = const [],
    this.settings = const {},
    this.settingsAccentColor,
    this.showToolbar = true,
    this.showDrawingToolbar = true,
    this.fullscreen = false,
    this.restoreSettings = false,
    this.settingsKey = 'reusable_chart',
    this.onTimeframeChanged,
    this.onIndicatorsChanged,
    this.onOlderHistoryRequested,
    this.historyPageRevision = 0,
    this.hasMoreHistory = true,
    this.onClosePosition,
    this.onPageNavigation,
    this.onFullscreen,
  });

  final String symbol;
  final List<ChartCandle> candles;
  final int digits;
  final String timeframe;
  final double? currentPrice;
  final List<String> indicators;
  final Map<String, Object> settings;
  final Color? settingsAccentColor;
  final bool showToolbar, showDrawingToolbar, fullscreen, restoreSettings;
  final String settingsKey;
  final ValueChanged<String>? onTimeframeChanged;
  final ValueChanged<List<String>>? onIndicatorsChanged;
  final ValueChanged<DateTime>? onOlderHistoryRequested;
  final int historyPageRevision;
  final bool hasMoreHistory;
  final Future<String?> Function(Map<String, dynamic> order,
      {required double closePrice})? onClosePosition;
  final ValueChanged<int>? onPageNavigation;
  final VoidCallback? onFullscreen;

  @override
  State<ReusableTradingChart> createState() => _ReusableTradingChartState();
}

class _ReusableTradingChartState extends State<ReusableTradingChart> {
  late final ChartHost _host;
  late final NativeChartController _controller;

  @override
  void initState() {
    super.initState();
    _createController();
  }

  void _createController() {
    _host = ChartHost(
      onClosePosition: widget.onClosePosition,
      onPageNavigation: widget.onPageNavigation,
      onOlderHistoryRequested: (before) =>
          widget.onOlderHistoryRequested?.call(before),
    );
    _controller = NativeChartController(
      _host,
      scope: widget.settingsKey,
      settingsScope: widget.settingsKey,
      timeframe: widget.timeframe,
      restoreSettings: widget.restoreSettings,
      externalDataMode: true,
    );
    for (final entry in widget.settings.entries) {
      _controller.setSetting(entry.key, entry.value, save: false);
    }
    _controller.setIndicators(widget.indicators);
    _controller.setExternalData(
      widget.symbol,
      widget.digits,
      widget.candles.map((item) => item.toChartBar()).toList(growable: false),
    );
    _controller.setExternalPrice(widget.currentPrice);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    SizeConfig.bind(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (Appcolor.darkModeEnabled.value != isDark) {
      Appcolor.darkModeEnabled.value = isDark;
    }
  }

  @override
  void didUpdateWidget(covariant ReusableTradingChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    final candlesChanged = oldWidget.symbol != widget.symbol ||
        oldWidget.digits != widget.digits ||
        !identical(oldWidget.candles, widget.candles);
    if (candlesChanged) {
      _controller.setExternalData(
        widget.symbol,
        widget.digits,
        widget.candles.map((item) => item.toChartBar()).toList(growable: false),
      );
    }
    if (candlesChanged || oldWidget.currentPrice != widget.currentPrice) {
      _controller.setExternalPrice(widget.currentPrice);
    }
    if (oldWidget.historyPageRevision != widget.historyPageRevision) {
      _controller.completeExternalHistoryPage(
        hasMore: widget.hasMoreHistory,
      );
    }
    if (oldWidget.timeframe != widget.timeframe &&
        _controller.interval.label != widget.timeframe) {
      _controller.setExternalInterval(widget.timeframe);
    }
    if (!identical(oldWidget.indicators, widget.indicators)) {
      _controller.setIndicators(widget.indicators);
    }
    if (!identical(oldWidget.settings, widget.settings)) {
      for (final entry in widget.settings.entries) {
        _controller.setSetting(entry.key, entry.value, save: false);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TradingChart(
      controller: _controller,
      scope: ChartIndicatorScope.standalone,
      showToolbar: widget.showToolbar,
      showDrawingToolbar: widget.showDrawingToolbar,
      settingsAccentColor: widget.settingsAccentColor,
      fullscreen: widget.fullscreen,
      onFullscreen: widget.onFullscreen,
      onIntervalChanged: (value) {
        widget.onTimeframeChanged?.call(value);
      },
      onIndicatorsChanged: (value) {
        widget.onIndicatorsChanged?.call(value);
      },
    );
  }
}
