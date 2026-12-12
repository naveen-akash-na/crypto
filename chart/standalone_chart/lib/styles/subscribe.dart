import 'package:flutter/material.dart';

class ChartPayloadSubscriber {
  void sendChartPayload(String message) {}
  void sendChartQuote(String message) {}
}

class ChartTradingDataSubscriber {
  void setChartTradingData(List<Map<String, dynamic>> orders) {}
}
