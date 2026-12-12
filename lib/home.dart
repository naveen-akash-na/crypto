import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import 'controllers/marketController.dart';
import 'controllers/statisticsController.dart';
import 'controllers/watchlistController.dart';
import 'screens/market/marketScreen.dart';
import 'screens/statistics/statisticsScreen.dart';
import 'screens/watchlist/watchlistScreen.dart';
import 'utils/appStrings.dart';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int selectedIndex = 0;
  static const screens = [
    MarketScreen(),
    StatisticsScreen(),
    WatchlistScreen(),
  ];
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_tabTitle(selectedIndex)),
        actions: [
          IconButton(
            tooltip: AppStrings.text('navigation.refresh'),
            onPressed: () {
              if (selectedIndex == 0) {
                Get.find<MarketController>().load(reset: true);
              }
              if (selectedIndex == 1) Get.find<StatisticsController>().load();
              if (selectedIndex == 2) {
                Get.find<WatchlistController>().refreshCoins();
              }
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(index: selectedIndex, children: screens),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) => setState(() => selectedIndex = index),
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.show_chart),
            label: AppStrings.text('navigation.markets'),
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            label: AppStrings.text('navigation.statistics'),
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_border),
            label: AppStrings.text('navigation.watchlist'),
          ),
        ],
      ),
    );
  }

  String _tabTitle(int index) => switch (index) {
    0 => AppStrings.text('navigation.markets'),
    1 => AppStrings.text('navigation.statistics'),
    _ => AppStrings.text('navigation.watchlist'),
  };
}
