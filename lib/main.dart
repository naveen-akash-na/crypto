import 'package:material_ui/material_ui.dart';
// GetMaterialApp requires Flutter's ThemeData; other widgets use material_ui.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' as flutter;
import 'package:get/get.dart';

import 'colors/appColors.dart';
import 'controllers/marketController.dart';
import 'controllers/statisticsController.dart';
import 'controllers/watchlistController.dart';
import 'displaySize/size.dart';
import 'home.dart';
import 'repositories/cryptoRepository.dart';
import 'services/apiService.dart';
import 'services/storageService.dart';
import 'utils/appStrings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppStrings.load();
  SizeConfig.initializeViewMetrics();
  SizeConfig.applyInitialOrientation();
  runApp(MyApp());
}

class AppBindings extends Bindings {
  @override
  void dependencies() {
    Get.put(ApiService(), permanent: true);
    Get.put(CryptoRepository(Get.find<ApiService>()), permanent: true);
    Get.put(StorageService(), permanent: true);
    Get.put(
      WatchlistController(
        Get.find<StorageService>(),
        Get.find<CryptoRepository>(),
      ),
      permanent: true,
    );
    Get.put(
      MarketController(
        Get.find<CryptoRepository>(),
        storage: Get.find<StorageService>(),
      ),
      permanent: true,
    );
    Get.put(
      StatisticsController(Get.find<CryptoRepository>()),
      permanent: true,
    );
  }
}

class MyApp extends StatelessWidget {
  MyApp({super.key, Bindings? bindings}) : bindings = bindings ?? AppBindings();
  final Bindings bindings;
  @override
  Widget build(BuildContext context) => GetMaterialApp(
    debugShowCheckedModeBanner: false,
    title: AppStrings.text('app.title'),
    initialBinding: bindings,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: flutter.ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: Appcolors.background,
      colorScheme: flutter.ColorScheme.fromSeed(
        seedColor: Appcolors.appTheme,
        surface: Appcolors.background,
      ),
      appBarTheme: const flutter.AppBarTheme(
        backgroundColor: Appcolors.background,
        surfaceTintColor: flutter.Colors.transparent,
        centerTitle: false,
      ),
      cardTheme: flutter.CardThemeData(
        color: Appcolors.card,
        elevation: 0,
        shape: flutter.RoundedRectangleBorder(
          borderRadius: flutter.BorderRadius.circular(16),
        ),
      ),
    ),
    darkTheme: flutter.ThemeData(
      useMaterial3: true,
      brightness: flutter.Brightness.dark,
      scaffoldBackgroundColor: const flutter.Color(0xFF11131A),
      colorScheme: flutter.ColorScheme.fromSeed(
        seedColor: Appcolors.appTheme,
        brightness: flutter.Brightness.dark,
        surface: const flutter.Color(0xFF11131A),
      ),
      appBarTheme: const flutter.AppBarTheme(
        backgroundColor: flutter.Color(0xFF11131A),
        surfaceTintColor: flutter.Colors.transparent,
        centerTitle: false,
      ),
      cardTheme: flutter.CardThemeData(
        color: const flutter.Color(0xFF1D2029),
        elevation: 0,
        shape: flutter.RoundedRectangleBorder(
          borderRadius: flutter.BorderRadius.all(flutter.Radius.circular(16)),
        ),
      ),
    ),
    themeMode: flutter.ThemeMode.dark,
    builder: (context, child) =>
        SizeConfig.rebuild(() => child ?? const SizedBox.shrink()),
    home: const Home(),
  );
}
