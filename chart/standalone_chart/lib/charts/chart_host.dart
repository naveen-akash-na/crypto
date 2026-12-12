import 'package:flutter/foundation.dart';
import 'package:reusable_trading_chart/styles/subscribe.dart';

/// Host hooks for a chart that is embedded in another app.
class ChartHost {
  const ChartHost({
    this.onHistoryRequest,
    this.onCancelRequests,
    this.onOlderHistoryRequested,
    this.onClosePosition,
    this.onPageNavigation,
  });

  final void Function(String request, ChartPayloadSubscriber chart)?
      onHistoryRequest;
  final void Function(List<String> requestIds)? onCancelRequests;
  final ValueChanged<DateTime>? onOlderHistoryRequested;
  bool get canRequestOlderHistory => onOlderHistoryRequested != null;
  final Future<String?> Function(Map<String, dynamic> order,
      {required double closePrice})? onClosePosition;
  final void Function(int page)? onPageNavigation;

  void requestChartHistory(String request, ChartPayloadSubscriber chart) =>
      onHistoryRequest?.call(request, chart);
  void cancelChartRequests(List<String> ids) => onCancelRequests?.call(ids);
  void requestOlderHistory(DateTime before) =>
      onOlderHistoryRequested?.call(before);
  void registerNativeChart(ChartPayloadSubscriber chart) {}
  void unregisterNativeChart(ChartPayloadSubscriber chart) {}

  Future<String?> closeChartPosition(
    Map<String, dynamic> order, {
    required double closePrice,
  }) =>
      onClosePosition?.call(order, closePrice: closePrice) ??
      Future<String?>.value();

  void pageNavigation(int page) => onPageNavigation?.call(page);
}
