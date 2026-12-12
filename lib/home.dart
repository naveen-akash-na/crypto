import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import 'controllers/marketController.dart';
import 'controllers/statisticsController.dart';
import 'controllers/watchlistController.dart';
import 'displaySize/size.dart';
import 'colors/appColors.dart';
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
    SizeConfig.bind(context);
    return Scaffold(
      backgroundColor: Appcolors.background,
      appBar: AppBar(
        backgroundColor: Appcolors.background,
        foregroundColor: Appcolors.primaryText,
        title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _tabTitle(selectedIndex),
                style: TextStyle(fontSize: SizeConfig.font(20)),
              ),
            ],
        ),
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
            icon: Icon(Icons.refresh, size: SizeConfig.icon(24)),
          ),
        ],
      ),
      body: SafeArea(
        child: IndexedStack(index: selectedIndex, children: screens),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Appcolors.background,
        indicatorColor: Appcolors.appTheme.withValues(alpha: 0.20),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected)
                ? Appcolors.primaryText
                : Appcolors.secondaryText,
            fontWeight: FontWeight.w600,
          ),
        ),
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) => setState(() => selectedIndex = index),
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.show_chart, size: SizeConfig.icon(24)),
            label: AppStrings.text('navigation.markets'),
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined, size: SizeConfig.icon(24)),
            label: AppStrings.text('navigation.statistics'),
          ),
          NavigationDestination(
            icon: Icon(Icons.bookmark_border, size: SizeConfig.icon(24)),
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
