import 'package:crypto/home.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const new({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Crypto App',
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.noScaling,
            ),
            child: child!,
          );
        },
        home: Scaffold(
          appBar: AppBar(
            title: const Text('Crypto App'),
          ),
          body: Home(),
        ),
    );
  }
}

// import 'package:app/styles/constants.dart';
// import 'package:flutter/foundation.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:package_info_plus/package_info_plus.dart';

// import 'brandsconfig.dart';

// class SizeConfig {
//   static late double width=500, height=600, topPadding=20, bottompadding=20;
//   static double pixelRatio = 1.0;
//   static double viewportWidth = 0;
//   static double viewportHeight = 0;

//   static double get shortSide =>
//       viewportWidth < viewportHeight ? viewportWidth : viewportHeight;


//   // One design unit is 0.24% of the real window width. This is a styling
//   // proportion, not an Android density guess or a forced viewport width.
//   // For example a 15-unit font occupies 3.6% of the available width.
//   // Since logical width = physical width / DPR, the DPR cancels when these
//   // dimensions are painted. The portrait layout keeps its proportions when
//   // only Screen zoom changes. Height and system/keyboard insets stay native.
//   static const double designUnitWidthFraction = 0.0024;
//   static double get responsiveScale =>
//       viewportWidth.isFinite && viewportWidth > 0
//       ? viewportWidth * designUnitWidthFraction
//       : 1.0;
//   static double ui(num value) => value.toDouble() * responsiveScale;
//   static double font(num value) => ui(value);
//   // AutoSizeText 3 checks exact floating-point divisibility for min/step.
//   // Explicit candidates keep one-design-unit fitting steps without that
//   // assertion, including fractional original sizes and the exact minimum.
//   static List<double> fontSteps(num min, num max) {
//     final minimum = min.toDouble();
//     final maximum = max.toDouble();
//     if (!minimum.isFinite || !maximum.isFinite || minimum < 0) {
//       throw ArgumentError(
//         'Font bounds must be finite and the minimum nonnegative.',
//       );
//     }
//     final top = maximum < minimum ? minimum : maximum;
//     final sizes = <double>[font(top)];
//     for (var candidate = top.ceil() - 1; candidate > minimum; candidate--) {
//       sizes.add(font(candidate));
//     }
//     if (top > minimum) sizes.add(font(minimum));
//     return sizes;
//   }

//   static double icon(num value) => ui(value);
//   static double spacing(num value) => ui(value);
//   static double widgetHeight(num value) => ui(value);

//   // Establish an inherited dependency in each retained screen/widget. Reading
//   // a static number alone would leave previously created routes/styles stale.
//   static void bind(BuildContext context) {
//     MediaQuery.sizeOf(context);
//   }

//   static Widget rebuild(Widget Function() builder) => Builder(
//     builder: (context) {
//       bind(context);
//       return builder();
//     },
//   );

//   static void initializeViewMetrics() {
//     final views = WidgetsBinding.instance.platformDispatcher.views;
//     if (views.isEmpty) return;
//     final data = MediaQueryData.fromView(views.first);
//     if (!data.size.isEmpty) updateDimensions(data);
//   }

//   static String? _lastDisplayLog;
//   static bool _initialOrientationApplied = false;
//   static Future<void>? _brandConfigFuture;

//   static Future<void> initializeBrandConfig() =>
//       _brandConfigFuture ??= _initializeBrandConfig();

//   static Future<void> _initializeBrandConfig() async {
//     if (kIsWeb) return;
//     final packageInfo = await PackageInfo.fromPlatform();
//     constant.appVersion = packageInfo.version;
//     constant.VersionName = packageInfo.version;
//     config.init(packageInfo.packageName);
//     constant.setClarityCustomTag('Brand', constant.appname);
//   }

//   static void updateDimensions(MediaQueryData mediaQuery) {
//     pixelRatio = mediaQuery.devicePixelRatio;
//     viewportWidth = mediaQuery.size.width;
//     viewportHeight = mediaQuery.size.height;
//     width = mediaQuery.size.width;
//     if (kIsWeb) {
//       topPadding = 0;
//       bottompadding = 0;
//       height = mediaQuery.size.height;
//     } else {
//       topPadding = mediaQuery.viewPadding.top;
//       bottompadding = mediaQuery.viewPadding.bottom;
//       height = mediaQuery.size.height - topPadding;
//     }
//     if (kDebugMode) {
//       final metrics =
//           'dpr=$pixelRatio '
//           'viewport=${viewportWidth.toStringAsFixed(2)}x'
//           '${viewportHeight.toStringAsFixed(2)} '
//           'uiScale=${responsiveScale.toStringAsFixed(5)} textScaler=1.0';
//       if (metrics != _lastDisplayLog) {
//         _lastDisplayLog = metrics;
//         debugPrint('[DisplaySizing] Flutter $metrics');
//       }
//     }
//   }

//   static void applyInitialOrientation() {
//     if (kIsWeb || _initialOrientationApplied) return;
//     _initialOrientationApplied = true;
//     // Screen zoom must not change the app's orientation policy. These phone
//     // screens already request portrait in main(); keep that policy consistent.
//     const orientations = [DeviceOrientation.portraitUp];
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       SystemChrome.setPreferredOrientations(orientations);
//     });
//   }

//   Future<void> init(BuildContext context) async {
//     await initializeBrandConfig();
//     if (!context.mounted) return;
//     updateDimensions(MediaQuery.of(context));
//     applyInitialOrientation();
//   }
// }
