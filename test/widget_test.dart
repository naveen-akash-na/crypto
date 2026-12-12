import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
// The chart package's InkWell needs Flutter's Material surface in this test.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as material;
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_ui/material_ui.dart' as ui;
import 'package:reusable_trading_chart/reusable_trading_chart.dart';
import 'package:crypto/main.dart';
import 'package:crypto/models/chartModel.dart';
import 'package:crypto/models/coinModel.dart';
import 'package:crypto/controllers/marketController.dart';
import 'package:crypto/controllers/statisticsController.dart';
import 'package:crypto/controllers/watchlistController.dart';
import 'package:crypto/repositories/cryptoRepository.dart';
import 'package:crypto/services/apiService.dart';
import 'package:crypto/services/storageService.dart';
import 'package:crypto/utils/appStrings.dart';

class TestBindings extends Bindings {
  @override
  void dependencies() {
    Get.put(ApiService());
    Get.put(CryptoRepository(Get.find<ApiService>()));
    Get.put(StorageService());
    Get.put(
      WatchlistController(
        Get.find<StorageService>(),
        Get.find<CryptoRepository>(),
        autoLoad: false,
      ),
    );
    Get.put(
      MarketController(
        Get.find<CryptoRepository>(),
        autoLoad: false,
        enableRefresh: false,
      ),
    );
    Get.put(
      StatisticsController(Get.find<CryptoRepository>(), autoLoad: false),
    );
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await AppStrings.load();
  });

  test('coin model reads market fields and sparkline data', () {
    final coin = Coin.fromJson({
      'id': 'bitcoin',
      'name': 'Bitcoin',
      'symbol': 'btc',
      'current_price': 65000,
      'price_change_percentage_24h': -1.25,
      'sparkline_in_7d': {
        'price': [10, 11, 12],
      },
    });
    expect(coin.id, 'bitcoin');
    expect(coin.symbol, 'BTC');
    expect(coin.price, 65000);
    expect(coin.sparkline, [10, 11, 12]);
  });

  test('chart parser ignores malformed price rows', () {
    final chart = PriceChart.fromJson({
      'prices': [
        [1000, 2.5],
        ['bad', 3],
        [2000, 4.5],
      ],
    });
    expect(chart.points.length, 2);
    expect(chart.points.last.price, 4.5);
  });

  test('OHLC parser keeps valid real candle rows and skips malformed rows', () {
    final candles = parseOhlcCandles([
      [1000, 2, 4, 1, 3],
      ['bad', 2, 4, 1, 3],
    ]);
    expect(candles.length, 1);
    expect(candles.single.open, 2);
    expect(candles.single.high, 4);
    expect(candles.single.low, 1);
    expect(candles.single.close, 3);
  });

  testWidgets('home displays the three market research tabs', (tester) async {
    addTearDown(() => Get.deleteAll(force: true));
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MyApp(bindings: TestBindings()));
    await tester.pump();
    expect(find.text('Markets'), findsWidgets);
    expect(find.text('Statistics'), findsOneWidget);
    expect(find.text('Watchlist'), findsOneWidget);
    expect(find.text('Search coins or symbols'), findsOneWidget);
  });

  testWidgets('market coin row fits a compact phone width', (tester) async {
    addTearDown(() => Get.deleteAll(force: true));
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    tester.view.physicalSize = const Size(320, 720);
    tester.view.devicePixelRatio = 1;
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MyApp(bindings: TestBindings()));
    Get.find<MarketController>().visible.add(
      const Coin(
        id: 'bitcoin',
        name: 'Bitcoin',
        symbol: 'BTC',
        price: 65000,
        change24h: 1.4,
      ),
    );
    await tester.pump();
    expect(find.text('Bitcoin'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('supplied trading chart renders real OHLC candle inputs', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final candles = [
      ChartCandle(
        time: DateTime.utc(2026, 12, 10),
        open: 64000,
        high: 64800,
        low: 63700,
        close: 64500,
        volume: 1200,
      ),
      ChartCandle(
        time: DateTime.utc(2026, 12, 11),
        open: 64500,
        high: 65200,
        low: 64100,
        close: 64900,
        volume: 1400,
      ),
      ChartCandle(
        time: DateTime.utc(2026, 12, 12),
        open: 64900,
        high: 65800,
        low: 64600,
        close: 65500,
        volume: 1800,
      ),
    ];
    await tester.pumpWidget(
      ui.MaterialApp(
        home: ui.Scaffold(
          body: ui.SizedBox(
            height: 600,
            child: material.Material(
              child: ReusableTradingChart(
                symbol: 'BTC',
                timeframe: '1D',
                candles: candles,
                showDrawingToolbar: false,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(ReusableTradingChart), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
