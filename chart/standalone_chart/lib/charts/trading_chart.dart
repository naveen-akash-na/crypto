import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart' show Worker, ever, RxList, Obx;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reusable_trading_chart/styles/Colors.dart';
import 'package:reusable_trading_chart/styles/FontStyle.dart';
import 'package:reusable_trading_chart/styles/language.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:reusable_trading_chart/screens/charts/chart_indicator_selection.dart';
import 'chart_data.dart';
import 'chart_indicators.dart';
import 'chart_options.dart';

import 'package:reusable_trading_chart/styles/size.dart';
import 'package:reusable_trading_chart/styles/layout.dart';
import 'package:reusable_trading_chart/widgets/proportional_control.dart';

// Design lengths convert once; canvas coordinates and constraints stay logical.
double _u(num value) => SizeConfig.ui(value);

Color _hex(Object? value, Color fallback) {
  if (value is! String) return fallback;
  final n = int.tryParse(value.replaceAll('#', ''), radix: 16);
  return n == null || n < 0 || n > 0xffffff ? fallback : Color(0xff000000 | n);
}

Color _seriesHex(Object? value, Color fallback) => _hex(
    chartColorForTheme(value, darkMode: Appcolor.darkModeEnabled.value),
    fallback);
const _studyColors = [
  Color(0xff2962ff),
  Color(0xffff9800),
  Color(0xff9c27b0),
  Color(0xff00a7a1),
  Color(0xffe54880),
  Color(0xff607d8b)
];
const _tools = <String, String>{
  'trend': 'Trend line',
  'horizontal': 'Horizontal line',
  'vertical': 'Vertical line',
  'ray': 'Ray',
  'rectangle': 'Rectangle',
  'ellipse': 'Ellipse',
  'fib': 'Fibonacci retracement',
  'extension': 'Fibonacci extension (two-point projection)',
  'price': 'Price range',
  'date': 'Date range',
  'brush': 'Line segment',
  'text': 'Text',
  'buy': 'Buy marker',
  'sell': 'Sell marker'
};

// Keep the same rounded sheets, Inter typography and selected tiles as the app.
RoundedRectangleBorder get _sheetShape => RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(_u(20))),
    );
const chartQuickIntervals = ['1m', '5m', '15m', '1H', '4H', '1W', '1M', '1Y'];

/// Share timeframe favorites across every chart surface.
const String _chartFavoriteIntervalsPreferencesKey = 'chart_favorite_intervals';

final RxList<String> _sharedFavoriteIntervals =
    RxList<String>(chartQuickIntervals.toList());
RxList<String> chartFavoriteIntervals(ChartIndicatorScope scope) =>
    _sharedFavoriteIntervals;

void _publishChartFavoriteIntervals(List<String> values) {
  final current = _sharedFavoriteIntervals;
  if (!listEquals(current, values)) current.value = List<String>.of(values);
}

List<String> _readChartFavoriteIntervals(SharedPreferences prefs) {
  final hasSharedPreferences =
      prefs.containsKey(_chartFavoriteIntervalsPreferencesKey);
  final saved = hasSharedPreferences
      ? (prefs.getStringList(_chartFavoriteIntervalsPreferencesKey) ??
          <String>[])
      : <String>{
          for (final legacyKey in [
            'new_order_chart_favorite_intervals',
            'native_chart_favorite_intervals',
            'symbol_detail_chart_favorite_intervals',
            'multiple_chart_favorite_intervals',
          ])
            ...?prefs.getStringList(legacyKey),
        }.toList();
  final favoritesToPublish =
      !hasSharedPreferences && saved.isEmpty ? chartQuickIntervals : saved;
  final values = ChartInterval.all
      .where((interval) => favoritesToPublish.contains(interval.label))
      .map((interval) => interval.label)
      .toList();
  _publishChartFavoriteIntervals(values);
  if (!hasSharedPreferences) {
    unawaited(prefs.setStringList(
      _chartFavoriteIntervalsPreferencesKey,
      values,
    ));
  }
  return values;
}

Future<List<String>> loadChartFavoriteIntervals(
    ChartIndicatorScope scope) async {
  final prefs = Language.prefs ?? await SharedPreferences.getInstance();
  return _readChartFavoriteIntervals(prefs);
}

Widget _sheetHeading(String title) => Padding(
      padding: EdgeInsets.fromLTRB(
        appSheetHorizontalPadding,
        SizeConfig.ui(10),
        appSheetHorizontalPadding,
        SizeConfig.ui(12),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(
          child: Container(
              width: SizeConfig.ui(40),
              height: SizeConfig.ui(4),
              decoration: BoxDecoration(
                  color: Appcolor.grey4.withOpacity(.35),
                  borderRadius: BorderRadius.circular(SizeConfig.ui(4)))),
        ),
        SizedBox(height: SizeConfig.ui(22)),
        appSheetTitleWithClose(Text(title,
            style: FontUtil.GetStyle(
                fontSize: FontUtil.fontSize18,
                color: Appcolor.grey1,
                fontWeight: FontWeight.w600))),
      ]),
    );

Widget _optionTile(String label, bool selected, VoidCallback onTap,
        {Widget? trailing}) =>
    InkWell(
      borderRadius: BorderRadius.circular(SizeConfig.ui(8)),
      onTap: onTap,
      child: Container(
        alignment: Alignment.center,
        padding: EdgeInsets.symmetric(
          horizontal: SizeConfig.ui(8),
          vertical: SizeConfig.ui(6),
        ),
        decoration: BoxDecoration(
          color: selected
              ? Appcolor.greeen.withOpacity(.10)
              : Appcolor.surfaceColor,
          borderRadius: BorderRadius.circular(SizeConfig.ui(8)),
          border: Border.all(
              width: SizeConfig.ui(1),
              color:
                  selected ? Appcolor.greeen : Appcolor.grey4.withOpacity(.2)),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Flexible(
              child: Text(label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: FontUtil.GetStyle(
                      fontSize: FontUtil.fontSize14,
                      color: selected ? Appcolor.greeen : Appcolor.grey1,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.normal))),
          if (trailing != null) trailing,
        ]),
      ),
    );

Future<String?> chooseChartOption(BuildContext context, String title,
        Map<String, String> values, String selected) =>
    showModalBottomSheet<String>(
      isDismissible: true,
      enableDrag: true,
      context: context,
      isScrollControlled: true,
      backgroundColor: Appcolor.surfaceColor,
      shape: _sheetShape,
      builder: (ctx) {
        SizeConfig.bind(ctx);
        return SafeArea(
            child: FractionallySizedBox(
          heightFactor: values.length > 12
              ? .72
              : values.length > 6
                  ? .55
                  : .40,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _sheetHeading(title),
            Expanded(
                child: GridView.builder(
              padding: EdgeInsets.fromLTRB(
                appSheetHorizontalPadding,
                0,
                appSheetHorizontalPadding,
                SizeConfig.ui(20),
              ),
              itemCount: values.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: SizeConfig.ui(10),
                mainAxisSpacing: SizeConfig.ui(10),
                mainAxisExtent: _u(46),
              ),
              itemBuilder: (context, i) {
                SizeConfig.bind(context);

                final entry = values.entries.elementAt(i);
                return _optionTile(entry.value, entry.key == selected,
                    () => Navigator.pop(ctx, entry.key));
              },
            )),
          ]),
        ));
      },
    );

Future<String?> chooseChartInterval(
  BuildContext context,
  String current, {
  bool showFavorites = true,
  required ChartIndicatorScope scope,
}) async {
  final prefs = showFavorites ? await SharedPreferences.getInstance() : null;
  final favorites =
      prefs == null ? <String>{} : _readChartFavoriteIntervals(prefs).toSet();
  if (!context.mounted) return null;
  void toggleFavorite(String interval, StateSetter refresh) {
    if (prefs == null) return;
    refresh(() {
      if (!favorites.add(interval)) favorites.remove(interval);
    });
    final values = ChartInterval.all
        .where((item) => favorites.contains(item.label))
        .map((item) => item.label)
        .toList();
    unawaited(prefs.setStringList(
      _chartFavoriteIntervalsPreferencesKey,
      values,
    ));
    _publishChartFavoriteIntervals(values);
  }

  const groups = <String, List<String>>{
    'Minutes': [
      '1m',
      '2m',
      '3m',
      '4m',
      '5m',
      '6m',
      '10m',
      '12m',
      '15m',
      '20m',
      '30m',
      '45m'
    ],
    'Hours': ['1H', '2H', '3H', '4H', '6H', '8H', '12H'],
    'Days': ['1D', '2D', '3D'],
    'Weeks': ['1W', '2W'],
    'Months': ['1M', '3M', '6M'],
    'Years': ['1Y'],
  };
  var scrollGestureStartedAtTop = false;
  return showModalBottomSheet<String>(
    isDismissible: true,
    enableDrag: true,
    context: context,
    isScrollControlled: true,
    backgroundColor: Appcolor.surfaceColor,
    shape: _sheetShape,
    builder: (ctx) {
      SizeConfig.bind(ctx);
      return SafeArea(
          child: FractionallySizedBox(
        heightFactor: .76,
        child: StatefulBuilder(
          builder: (context, refresh) {
            SizeConfig.bind(context);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sheetHeading(Language.t('timeframes', 'Timeframes')),
                Expanded(
                    child: NotificationListener<ScrollNotification>(
                        onNotification: (notification) {
                          if (notification.depth != 0) return false;
                          if (notification is ScrollStartNotification &&
                              notification.dragDetails != null) {
                            scrollGestureStartedAtTop =
                                notification.metrics.pixels <=
                                    notification.metrics.minScrollExtent +
                                        SizeConfig.ui(.5);
                          } else if (notification is ScrollEndNotification) {
                            scrollGestureStartedAtTop = false;
                          }
                          if (notification is OverscrollNotification &&
                              scrollGestureStartedAtTop &&
                              notification.metrics.pixels <=
                                  notification.metrics.minScrollExtent +
                                      SizeConfig.ui(.5) &&
                              notification.overscroll < 0) {
                            scrollGestureStartedAtTop = false;
                            return closeAppPopup(ctx);
                          }
                          return false;
                        },
                        child: ListView(
                            padding: EdgeInsets.fromLTRB(
                              appSheetHorizontalPadding,
                              0,
                              appSheetHorizontalPadding,
                              SizeConfig.ui(20),
                            ),
                            children: [
                              if (showFavorites && favorites.isNotEmpty) ...[
                                Text(
                                  Language.t('favorites', 'Favorites'),
                                  style: FontUtil.GetStyle(
                                    fontSize: FontUtil.fontSize14,
                                    color: Appcolor.greeen,
                                  ),
                                ),
                                SizedBox(height: SizeConfig.ui(8)),
                                Wrap(
                                    spacing: SizeConfig.ui(8),
                                    runSpacing: SizeConfig.ui(8),
                                    children: [
                                      for (final tf in ChartInterval.all.where(
                                          (t) => favorites.contains(t.label)))
                                        SizedBox(
                                            width: SizeConfig.ui(62),
                                            height: SizeConfig.ui(34),
                                            child: _optionTile(
                                              tf.label,
                                              tf.label == current,
                                              () =>
                                                  Navigator.pop(ctx, tf.label),
                                            )),
                                    ]),
                                SizedBox(height: SizeConfig.ui(16)),
                              ],
                              for (final group in groups.entries) ...[
                                Text(group.key,
                                    style: FontUtil.GetStyle(
                                        fontSize: FontUtil.fontSize14,
                                        color: Appcolor.greeen)),
                                SizedBox(height: SizeConfig.ui(8)),
                                GridView(
                                    shrinkWrap: true,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    gridDelegate:
                                        SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: 3,
                                      mainAxisSpacing: SizeConfig.ui(8),
                                      crossAxisSpacing: SizeConfig.ui(8),
                                      mainAxisExtent: _u(40),
                                    ),
                                    children: [
                                      for (final tf in group.value)
                                        _optionTile(
                                          tf,
                                          tf == current,
                                          () {
                                            Navigator.pop(ctx, tf);
                                          },
                                          trailing: showFavorites
                                              ? InkWell(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    SizeConfig.ui(6),
                                                  ),
                                                  onTap: () => toggleFavorite(
                                                      tf, refresh),
                                                  child: Padding(
                                                      padding: EdgeInsets.only(
                                                        left: SizeConfig.ui(3),
                                                      ),
                                                      child: Icon(
                                                          favorites.contains(tf)
                                                              ? Icons
                                                                  .star_rounded
                                                              : Icons
                                                                  .star_border_rounded,
                                                          size:
                                                              SizeConfig.ui(17),
                                                          color: favorites
                                                                  .contains(tf)
                                                              ? Appcolor.greeen
                                                              : Appcolor
                                                                  .grey2)))
                                              : null,
                                        ),
                                    ]),
                                SizedBox(height: SizeConfig.ui(15)),
                              ],
                            ]))),
              ],
            );
          },
        ),
      ));
    },
  );
}

Future<String?> chooseChartType(BuildContext c, String current) =>
    chooseChartOption(
        c, Language.t('chartType', 'Chart type'), chartTypes, current);

Map<String, String> nativeChartActionOptions({bool includePreview = false}) => {
      'older': 'Load older history',
      'fit': 'Fit loaded history',
      'replay': 'Historical replay',
      if (includePreview) 'preview': 'Image preview',
      'date': 'Go to loaded date',
      'range': 'Load date range',
      'reset': 'Reset view',
    };

Future<void> applyNativeChartAction(
  BuildContext context,
  NativeChartController controller,
  String action, {
  Future<void> Function()? onPreview,
}) async {
  if (!context.mounted || controller.closed) return;
  switch (action) {
    case 'older':
      controller.requestOlder();
      break;
    case 'fit':
      controller.updateView(.15, 0);
      break;
    case 'reset':
      controller.resetView();
      break;
    case 'preview':
      await onPreview?.call();
      break;
    case 'replay':
      if (controller.displayBars.isNotEmpty) {
        controller.setReplay(math.max(1, controller.displayBars.length - 50));
      }
      break;
    case 'range':
      final now = DateTime.now();
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(1990),
        lastDate: now,
        initialDateRange: DateTimeRange(
          start: now.subtract(const Duration(days: 1)),
          end: now,
        ),
      );
      if (range != null && context.mounted && !controller.closed) {
        final loaded = controller.requestDateRange(
          range.start,
          range.end.add(const Duration(days: 1)),
        );
        if (!loaded) {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
            content: Text('Select a smaller range or a higher timeframe.'),
          ));
        }
      }
      break;
    case 'date':
      if (controller.displayBars.isEmpty) return;
      final date = await showDatePicker(
        context: context,
        initialDate: controller.displayBars.last.time.toLocal(),
        firstDate: controller.displayBars.first.time.toLocal(),
        lastDate: controller.displayBars.last.time.toLocal(),
      );
      if (date != null && context.mounted && !controller.closed) {
        final index = controller.displayBars.indexWhere(
          (bar) => !bar.time.toLocal().isBefore(date),
        );
        if (index >= 0) {
          controller.updateView(
            controller.zoom,
            (controller.displayBars.length - 1 - index).toDouble(),
          );
        }
      }
      break;
  }
}

/// Opens the reusable chart actions sheet and applies the selected action.
/// The preview action is included only when the caller can provide a preview
/// callback (the embedded chart widget owns its RepaintBoundary).
Future<void> showNativeChartActions(
  BuildContext context,
  NativeChartController controller, {
  Future<void> Function()? onPreview,
}) async {
  final actions = nativeChartActionOptions(includePreview: onPreview != null);
  final action = await chooseChartOption(
    context,
    'Chart actions',
    actions,
    '',
  );
  if (action == null) return;
  await applyNativeChartAction(
    context,
    controller,
    action,
    onPreview: onPreview,
  );
}

/// Same widget on the main chart, symbol detail, order form and multiple charts.
class TradingChart extends StatefulWidget {
  const TradingChart(
      {super.key,
      required this.controller,
      required this.scope,
      this.showToolbar = true,
      this.sharedOptions = false,
      this.onFullscreen,
      this.onMultiple,
      this.extraToolbar,
      this.fullscreen = false,
      this.showDrawingToolbar = false,
      this.drawingToolsOpen,
      this.onDrawingToolsOpenChanged,
      this.indicatorPanelHeight,
      this.fixedPlotHeight,
      this.pinDrawingActionsAtBottom = false,
      this.onIntervalChanged,
      this.onIndicatorsChanged,
      this.settingsAccentColor});
  final NativeChartController controller;
  final ChartIndicatorScope scope;
  final bool showToolbar, sharedOptions, fullscreen, showDrawingToolbar;
  final double? indicatorPanelHeight;
  final double? fixedPlotHeight;
  final bool? drawingToolsOpen;
  final bool pinDrawingActionsAtBottom;
  final ValueChanged<bool>? onDrawingToolsOpenChanged;
  final VoidCallback? onFullscreen, onMultiple;
  final ValueChanged<String>? onIntervalChanged;
  final ValueChanged<List<String>>? onIndicatorsChanged;
  final Color? settingsAccentColor;
  final Widget? extraToolbar;
  @override
  State<TradingChart> createState() => _TradingChartState();
}

/// Opens the chart's drawing toolbar when it is collapsed.
class ChartDrawingToolsOpenButton extends StatelessWidget {
  const ChartDrawingToolsOpenButton({
    super.key,
    required this.onPressed,
    this.size = 30,
  });

  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    final edgeShape = BorderRadius.only(
      topRight: Radius.circular(_u(18)),
      bottomRight: Radius.circular(_u(18)),
    );
    return Material(
      color: Appcolor.greeen,
      borderRadius: edgeShape,
      child: InkWell(
        borderRadius: edgeShape,
        onTap: onPressed,
        child: SizedBox(
          width: _u(size) * .72,
          height: _u(size),
          child: Center(
            child: Icon(
              Icons.chevron_right_rounded,
              size: _u(size) * .72,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

/// Closes the chart's drawing toolbar while it is expanded.
class ChartDrawingToolsCloseButton extends StatelessWidget {
  const ChartDrawingToolsCloseButton({
    super.key,
    required this.onPressed,
    this.size = 30,
  });

  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    return Material(
      color: Appcolor.greeen,
      borderRadius: BorderRadius.circular(_u(size) / 2),
      child: InkWell(
        borderRadius: BorderRadius.circular(_u(size) / 2),
        onTap: onPressed,
        child: SizedBox(
          width: _u(size),
          height: _u(size),
          child: Center(
            child: SvgPicture.asset(
              'packages/reusable_trading_chart/assets/icons/chart_tools_toggle.svg',
              width: _u(size) * .62,
              height: _u(size) * .62,
              colorFilter: const ColorFilter.mode(
                Colors.white,
                BlendMode.srcIn,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TradingChartState extends State<TradingChart> {
  NativeChartController get c => widget.controller;
  final _capture = GlobalKey();
  String? _expandedPositionId;
  final Set<String> _closingPositionIds = <String>{};
  Offset? _crosshair, _start, _end, _moveStart;
  bool _drawingRailOpen = true;
  ChartDrawing? _moving;
  ChartDrawing? _selectedDrawing;
  int? get _selected {
    final drawing = _selectedDrawing;
    if (drawing == null) return null;
    final index = c.drawings.indexOf(drawing);
    return index < 0 ? null : index;
  }

  set _selected(int? index) {
    _selectedDrawing = index != null && index >= 0 && index < c.drawings.length
        ? c.drawings[index]
        : null;
  }

  _ChartLayout? _axisStartLayout;
  double _axisStartY = 0;
  double _timeStartZoom = 1, _timeStartPan = 0, _timeWidth = 1;
  Timer? _clock, _replayTimer;
  Worker? _themeWorker;
  List<String> get _favorites => chartFavoriteIntervals(widget.scope);
  Future<void> _loadFavorites() async =>
      loadChartFavoriteIntervals(widget.scope);

  double? _lastUiUnit;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    SizeConfig.bind(context);
    final nextUnit = _u(1);
    if (_lastUiUnit != null && _lastUiUnit != nextUnit) {
      _axisStartLayout = null;
      _crosshair = null;
      _start = null;
      _end = null;
      _moveStart = null;
      _moving = null;
    }
    _lastUiUnit = nextUnit;
  }

  @override
  void initState() {
    super.initState();
    _themeWorker = ever<bool>(Appcolor.darkModeEnabled, (_) {
      if (mounted) setState(() {});
    });
    unawaited(_loadFavorites());
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && c.settings['countdown'] == true) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant TradingChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != c) {
      _axisStartLayout = null;
      _selected = null;
      _crosshair = null;
      _start = null;
      _end = null;
      _moveStart = null;
      _moving = null;
      _expandedPositionId = null;
      _closingPositionIds.clear();
    }
  }

  @override
  void dispose() {
    _themeWorker?.dispose();
    _clock?.cancel();
    _replayTimer?.cancel();
    super.dispose();
  }

  void _selectInterval(String value) {
    if (c.closed || value == c.interval.label) return;
    c.selectInterval(value);
    widget.onIntervalChanged?.call(value);
  }

  Future<void> _chooseInterval() async {
    final v = await chooseChartInterval(context, c.interval.label,
        scope: widget.scope);
    if (v != null && mounted && !c.closed) _selectInterval(v);
    if (mounted) unawaited(_loadFavorites());
  }

  Future<void> _chooseType() async {
    final v = await chooseChartType(context, c.type);
    if (v != null && !c.closed) c.setSetting('chartType', v);
  }

  Future<void> _indicators() async {
    await ChartIndicatorSelection.showSheet(
      context,
      scope: widget.scope,
      onChanged: (values) {
        c.setIndicators(values);
        widget.onIndicatorsChanged?.call(List<String>.unmodifiable(values));
      },
    );
  }

  Widget _button(IconData icon, String tip, VoidCallback action) => IconButton(
      tooltip: tip,
      visualDensity: VisualDensity.standard,
      padding: EdgeInsets.symmetric(horizontal: SizeConfig.ui(3)),
      constraints: BoxConstraints(
        minHeight: SizeConfig.ui(22),
        minWidth: SizeConfig.ui(24),
      ),
      iconSize: SizeConfig.ui(18),
      color: Appcolor.grey1,
      onPressed: action,
      icon: Icon(icon));
  Widget _assetAction(String asset, String label, VoidCallback action,
          {bool expand = false}) =>
      Tooltip(
        message: label,
        child: InkWell(
            onTap: action,
            borderRadius: BorderRadius.circular(SizeConfig.ui(6)),
            child: SizedBox(
                width: SizeConfig.ui(26),
                height: SizeConfig.ui(28),
                child: Padding(
                  padding: EdgeInsets.all(SizeConfig.ui(3)),
                  child: expand
                      ? Container(
                          decoration: BoxDecoration(
                            color: Appcolor.greeen,
                            borderRadius:
                                BorderRadius.circular(SizeConfig.ui(6)),
                          ),
                          alignment: Alignment.center,
                          child: SvgPicture.asset(asset),
                        )
                      : SvgPicture.asset(asset,
                          colorFilter: ColorFilter.mode(
                              Appcolor.black, BlendMode.srcIn)),
                ))),
      );

  Widget _timeChip(String value) {
    final active = value == c.interval.label;
    return InkWell(
      onTap: () => _selectInterval(value),
      borderRadius: BorderRadius.circular(SizeConfig.ui(6)),
      child: Container(
        height: SizeConfig.ui(28),
        constraints: BoxConstraints(minWidth: SizeConfig.ui(31)),
        alignment: Alignment.center,
        margin: EdgeInsets.symmetric(horizontal: SizeConfig.ui(1)),
        padding: EdgeInsets.symmetric(horizontal: SizeConfig.ui(4)),
        decoration: BoxDecoration(
            color:
                active ? Appcolor.red.withOpacity(.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(SizeConfig.ui(6))),
        child: Text(value,
            style: FontUtil.GetStyle(
                fontSize: FontUtil.fontSize11,
                color: active ? Appcolor.red : Appcolor.grey2,
                fontWeight: active ? FontWeight.w700 : FontWeight.normal)),
      ),
    );
  }

  Future<void> _toolbarMore() async {
    final choice = await chooseChartOption(
        context,
        Language.t('chartOptions', 'Chart options'),
        {
          if (!widget.sharedOptions) ...{
            'type': Language.t('chartType', 'Chart type'),
            'indicators': Language.t('indicators', 'Indicators'),
          },
          'drawing': 'Drawing tools',
          'actions': 'Chart actions',
          'reset': 'Reset view',
        },
        '');
    if (!mounted || c.closed) return;
    switch (choice) {
      case 'type':
        await _chooseType();
        break;
      case 'indicators':
        await _indicators();
        break;
      case 'drawing':
        await _drawMenu();
        break;
      case 'actions':
        await _more();
        break;
      case 'reset':
        c.resetView();
        setState(() => _crosshair = null);
        break;
    }
  }

  Widget _toolbar() {
    final intervals = widget.scope == ChartIndicatorScope.standalone
        ? chartQuickIntervals
        : _favorites;
    return ColoredBox(
      color: Appcolor.bgColor,
      child: SizedBox(
        height: widget.sharedOptions ? 32 : 38,
        child: Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const ClampingScrollPhysics(),
                child: Row(
                  children: [
                    for (final interval in intervals) _timeChip(interval)
                  ],
                ),
              ),
            ),
            _assetAction(
              'packages/reusable_trading_chart/assets/icons/chart_toolbar_settings.svg',
              'Chart settings',
              () => showNativeChartSettings(context, c, accentColor: widget.settingsAccentColor),
            ),
            SizedBox(width: SizeConfig.ui(4)),
          ],
        ),
      ),
    );
  }

  Future<bool?> _confirmRemoveAllDrawings() => showDialog<bool>(
        context: context,
        builder: (ctx) {
          SizeConfig.bind(ctx);
          return AlertDialog(
            backgroundColor: Appcolor.surfaceColor,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(SizeConfig.ui(16)),
            ),
            title: Text(
              Language.t('removeAllDrawings', 'Remove all drawings?'),
              style: TextStyle(
                color: Appcolor.black,
                fontSize: SizeConfig.font(18),
              ),
            ),
            actions: [
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Appcolor.grey1),
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(Language.cancel),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Appcolor.red),
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(Language.remove),
              ),
            ],
            titlePadding: EdgeInsets.fromLTRB(
              appSheetHorizontalPadding,
              SizeConfig.ui(24),
              appSheetHorizontalPadding,
              SizeConfig.ui(20),
            ),
            actionsPadding: EdgeInsets.fromLTRB(
              appSheetHorizontalPadding,
              0,
              appSheetHorizontalPadding,
              SizeConfig.ui(24),
            ),
            buttonPadding: EdgeInsets.symmetric(horizontal: SizeConfig.ui(8)),
          );
        },
      );

  Future<void> _drawMenu() async {
    if (c.type == 'columns') {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
          content: Text('Price drawings require a price chart.')));
      return;
    }
    final v = await chooseChartOption(
        context,
        'Drawings',
        {
          ..._tools,
          'undo': 'Undo',
          'redo': 'Redo',
          'hide': c.drawingsVisible ? 'Hide drawings' : 'Show drawings',
          'lock': c.drawingsLocked ? 'Unlock drawings' : 'Lock drawings',
          'delete': 'Delete selected',
          'clear': 'Remove all drawings'
        },
        c.drawingTool ?? '');
    if (v == null || !mounted || c.closed) return;
    switch (v) {
      case 'undo':
        c.undo();
        break;
      case 'redo':
        c.redo();
        break;
      case 'hide':
        c.toggleDrawings();
        break;
      case 'lock':
        c.lockDrawings();
        break;
      case 'delete':
        if (_selected != null) c.removeDrawing(_selected!);
        _selected = null;
        break;
      case 'clear':
        final yes = await _confirmRemoveAllDrawings();
        if (yes == true && !c.closed) c.clearDrawings();
        _selected = null;
        break;
      default:
        c.setDrawingTool(v);
        _selected = null;
    }
    if (mounted) setState(() {});
  }

  Future<void> _runDrawingAction(String key) async {
    switch (key) {
      case 'undo':
        c.undo();
        break;
      case 'redo':
        c.redo();
        break;
      case 'hide':
        c.toggleDrawings();
        break;
      case 'lock':
        c.lockDrawings();
        break;
      case 'delete':
        if (_selected != null) {
          c.removeDrawing(_selected!);
          _selected = null;
        }
        break;
      case 'clear':
        final yes = await _confirmRemoveAllDrawings();
        if (yes == true && mounted && !c.closed) {
          c.clearDrawings();
          _selected = null;
        }
        break;
      default:
        if (c.type == 'columns') {
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            const SnackBar(
                content: Text('Price drawings require a price chart.')),
          );
        } else {
          c.setDrawingTool(c.drawingTool == key ? null : key);
          _selected = null;
          _crosshair = null;
        }
    }
    if (mounted && !c.closed) setState(() {});
  }

  bool get _isDrawingRailOpen => widget.drawingToolsOpen ?? _drawingRailOpen;
  void _toggleDrawingRail() {
    final next = !_isDrawingRailOpen;
    if (widget.onDrawingToolsOpenChanged != null) {
      widget.onDrawingToolsOpenChanged!(next);
    } else {
      setState(() => _drawingRailOpen = next);
    }
  }

  Widget _drawingToolsToggle({double width = 48, double height = 42}) =>
      _isDrawingRailOpen
          ? ChartDrawingToolsCloseButton(
              size: math.min(width, height),
              onPressed: _toggleDrawingRail,
            )
          : ChartDrawingToolsOpenButton(
              size: math.min(width, height),
              onPressed: _toggleDrawingRail,
            );

  Widget _drawingToolbar(
    Color background,
    Color foreground, {
    bool showToggle = false,
    bool pinActionsAtBottom = false,
  }) {
    const items = <({String key, String label, IconData icon})>[
      (key: 'trend', label: 'Trend line', icon: Icons.show_chart),
      (
        key: 'horizontal',
        label: 'Horizontal line',
        icon: Icons.horizontal_rule
      ),
      (
        key: 'vertical',
        label: 'Vertical line',
        icon: Icons.vertical_align_center
      ),
      (key: 'ray', label: 'Ray', icon: Icons.trending_up),
      (key: 'rectangle', label: 'Rectangle', icon: Icons.crop_square),
      (key: 'ellipse', label: 'Ellipse', icon: Icons.circle_outlined),
      (
        key: 'fib',
        label: 'Fibonacci retracement',
        icon: Icons.stacked_line_chart
      ),
      (key: 'extension', label: 'Fibonacci extension', icon: Icons.timeline),
      (key: 'price', label: 'Price range', icon: Icons.straighten),
      (key: 'date', label: 'Date range', icon: Icons.date_range),
      (key: 'brush', label: 'Brush', icon: Icons.gesture),
      (key: 'text', label: 'Text', icon: Icons.text_fields),
      (key: 'buy', label: 'Buy marker', icon: Icons.north_east),
      (key: 'sell', label: 'Sell marker', icon: Icons.south_east),
      (key: 'undo', label: 'Undo drawing', icon: Icons.undo),
      (key: 'redo', label: 'Redo drawing', icon: Icons.redo),
      (
        key: 'hide',
        label: 'Show or hide drawings',
        icon: Icons.visibility_outlined
      ),
      (key: 'lock', label: 'Lock or unlock drawings', icon: Icons.lock_outline),
      (
        key: 'delete',
        label: 'Delete selected drawing',
        icon: Icons.delete_outline
      ),
      (
        key: 'clear',
        label: 'Remove all drawings',
        icon: Icons.delete_sweep_outlined
      ),
    ];
    final pinnedItems = pinActionsAtBottom
        ? items.sublist(items.length - 2)
        : const <({String key, String label, IconData icon})>[];
    final scrollingItems =
        pinActionsAtBottom ? items.sublist(0, items.length - 2) : items;
    final isDark =
        ThemeData.estimateBrightnessForColor(background) == Brightness.dark;
    final railColor =
        isDark ? const Color(0xff20232b) : const Color(0xfff7f8fb);
    final dividerColor = foreground.withOpacity(isDark ? .22 : .14);
    final railBorderColor =
        isDark ? const Color(0xff505766) : const Color(0xffa9bddc);
    return Container(
      width: SizeConfig.ui(48),
      padding: EdgeInsets.fromLTRB(
        SizeConfig.ui(3),
        SizeConfig.ui(9),
        SizeConfig.ui(3),
        SizeConfig.ui(4),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: railColor,
          borderRadius: BorderRadius.circular(SizeConfig.ui(22)),
          border: Border.all(color: railBorderColor, width: SizeConfig.ui(1)),
        ),
        child: Column(children: [
          if (showToggle)
            Padding(
              padding: EdgeInsets.only(
                top: SizeConfig.ui(4),
                bottom: SizeConfig.ui(2),
              ),
              child: _drawingToolsToggle(width: 32, height: 32),
            ),
          Expanded(
              child: ListView.separated(
            padding: EdgeInsets.symmetric(vertical: SizeConfig.ui(3)),
            physics: const ClampingScrollPhysics(),
            itemCount: scrollingItems.length,
            separatorBuilder: (displayMetricsContext, index) {
              SizeConfig.bind(displayMetricsContext);
              return (index == 3 || index == 9 || index == 13 || index == 17)
                  ? Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: SizeConfig.ui(7),
                      ),
                      child: Divider(
                          height: SizeConfig.ui(4), color: dividerColor))
                  : SizedBox(height: SizeConfig.ui(2));
            },
            itemBuilder: (ctx, index) {
              SizeConfig.bind(ctx);

              final item = scrollingItems[index];
              return _drawingToolButton(item, foreground, isDark);
            },
          )),
          if (pinnedItems.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.symmetric(horizontal: SizeConfig.ui(7)),
              child: Divider(height: SizeConfig.ui(4), color: dividerColor),
            ),
            for (final item in pinnedItems)
              _drawingToolButton(item, foreground, isDark),
          ],
        ]),
      ),
    );
  }

  Widget _drawingToolButton(
    ({String key, String label, IconData icon}) item,
    Color foreground,
    bool isDark,
  ) {
    final selected = item.key == c.drawingTool ||
        item.key == 'hide' && !c.drawingsVisible ||
        item.key == 'lock' && c.drawingsLocked;
    final color = selected ? Appcolor.selectedFilterBlue : foreground;
    return Tooltip(
      message: item.label,
      child: InkWell(
        onTap: () => unawaited(_runDrawingAction(item.key)),
        child: SizedBox(
          height: SizeConfig.ui(34),
          child: Center(
            child: Container(
              width: SizeConfig.ui(30),
              height: SizeConfig.ui(30),
              decoration: BoxDecoration(
                color: selected
                    ? Appcolor.selectedFilterBlue
                        .withOpacity(isDark ? .22 : .12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(SizeConfig.ui(6)),
              ),
              child: Icon(item.icon, size: SizeConfig.ui(18), color: color),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _more() => showNativeChartActions(
        context,
        c,
        onPreview: _preview,
      );
  Future<void> _preview() async {
    final boundary =
        _capture.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    try {
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null || !mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) {
          SizeConfig.bind(ctx);
          return Dialog(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
                padding: EdgeInsets.symmetric(
                    horizontal: appSheetHorizontalPadding,
                    vertical: SizeConfig.ui(8)),
                child: Text('Chart image preview')),
            Flexible(
                child: InteractiveViewer(
                    child: Image.memory(bytes.buffer.asUint8List()))),
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('Close'))
          ]));
        },
      );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            const SnackBar(content: Text('Image preview unavailable')));
    }
  }

  Widget _replay() => Row(children: [
        _button(Icons.play_arrow, 'Play replay', () {
          _replayTimer?.cancel();
          _replayTimer = Timer.periodic(const Duration(milliseconds: 650), (_) {
            if (c.closed ||
                c.replayEnd == null ||
                c.replayEnd! >= c.displayBars.length) {
              _replayTimer?.cancel();
              return;
            }
            c.setReplay(c.replayEnd! + 1);
          });
        }),
        _button(Icons.pause, 'Pause', () => _replayTimer?.cancel()),
        _button(
            Icons.skip_next,
            'Next candle',
            () => c.setReplay(
                math.min(c.displayBars.length, (c.replayEnd ?? 0) + 1))),
        Expanded(
            child: Text('Replay ${c.replayEnd}/${c.displayBars.length}',
                style: TextStyle(fontSize: SizeConfig.font(11)))),
        _button(Icons.close, 'Exit replay', () {
          _replayTimer?.cancel();
          c.setReplay(null);
        })
      ]);
  ChartDrawing _drawing(_ChartLayout g, Offset a, Offset b, String kind,
          {String text = ''}) =>
      ChartDrawing(kind, g.timeAt(a.dx), g.priceAt(a.dy), g.timeAt(b.dx),
          g.priceAt(b.dy),
          text: text);
  Future<void> _finishDrawing(_ChartLayout g) async {
    final a = _start, b = _end ?? _start, tool = c.drawingTool;
    _start = null;
    _end = null;
    if (a == null || b == null || tool == null) return;
    var text = '';
    if (tool == 'text') {
      final input = TextEditingController();
      final value = await showDialog<String>(
        context: context,
        builder: (ctx) {
          SizeConfig.bind(ctx);
          return AlertDialog(
            title: const Text('Annotation'),
            content: TextField(controller: input, autofocus: true),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              TextButton(
                  onPressed: () => Navigator.pop(ctx, input.text),
                  child: const Text('Add'))
            ],
            titlePadding: EdgeInsets.fromLTRB(
              appSheetHorizontalPadding,
              SizeConfig.ui(24),
              appSheetHorizontalPadding,
              0,
            ),
            contentPadding: EdgeInsets.fromLTRB(
              appSheetHorizontalPadding,
              SizeConfig.ui(16),
              appSheetHorizontalPadding,
              SizeConfig.ui(24),
            ),
            actionsPadding: EdgeInsets.fromLTRB(
              appSheetHorizontalPadding,
              0,
              appSheetHorizontalPadding,
              SizeConfig.ui(24),
            ),
            buttonPadding: EdgeInsets.symmetric(horizontal: SizeConfig.ui(8)),
          );
        },
      );
      input.dispose();
      if (value == null || !mounted || c.closed) return;
      text = value;
    }
    c.addDrawing(_drawing(g, a, b, tool, text: text));
    if (mounted) setState(() {});
  }

  int? _hit(_ChartLayout g, Offset p) {
    if (!g.valid ||
        !g.plot.contains(p) ||
        !c.drawingsVisible ||
        c.type == 'columns' ||
        !p.dx.isFinite ||
        !p.dy.isFinite) return null;
    final selected = _selected;
    int? areaHit;
    // A visible stroke/label wins over a containing shape. Within the same
    // priority, prefer the last painted (topmost) drawing.
    for (var i = c.drawings.length - 1; i >= 0; i--) {
      final geometry = _DrawingGeometry.of(g, c.drawings[i]);
      final hit = geometry?.hit(p, g.u(10),
          selected: i == selected, handleTolerance: g.u(14));
      if (hit == _DrawingHit.stroke) return i;
      if (hit == _DrawingHit.area) areaHit ??= i;
    }
    return areaHit;
  }

  void _clearAxisCrosshair() {
    if (_crosshair != null) setState(() => _crosshair = null);
  }

  void _startAxisDrag(_ChartLayout g, Offset localPosition) {
    _axisStartLayout = g;
    _axisStartY = localPosition.dy.clamp(0.0, g.plot.height).toDouble();
    _clearAxisCrosshair();
  }

  // Use the pointer's original distance from the bottom of the price scale,
  // as the original TradingView chart does. Keep the initial range snapshot
  // for the entire drag; incoming live candles cannot change the scale.
  void _scalePriceAxis(_ChartLayout g, double startY, double delta) {
    if (c.closed || !g.valid || !delta.isFinite) return;
    final height = math.max(_u(1), g.plot.height);
    final padding = math.max(_u(1), .2 * (height - _u(1)));
    final startDistance = height - startY;
    final currentDistance = math.max(0.0, height - startY - delta);
    final factor =
        math.max(.1, (startDistance + padding) / (currentDistance + padding));
    final center = g.min + (g.max - g.min) / 2;
    final span = math.max(g.minimumPriceSpan, (g.max - g.min) * factor);
    _setManualRange(g, center - span / 2, center + span / 2);
  }

  void _setManualRange(_ChartLayout g, double min, double max,
      {bool notify = true}) {
    if (!min.isFinite || !max.isFinite || max <= min) return;
    final low = g.inverse(min);
    final high = g.inverse(max);
    if (!low.isFinite || !high.isFinite || high <= low) return;
    c.setManualPriceRange(low, high, notify: notify);
  }

  void _shiftPriceRange(_ChartLayout g, double fraction) {
    if (!fraction.isFinite) return;
    final manual = c.manualPriceRange;
    final low = manual == null ? g.min : g.convert(manual.min);
    final high = manual == null ? g.max : g.convert(manual.max);
    final shift =
        (high - low) * fraction * (c.settings['invert'] == true ? -1 : 1);
    _setManualRange(g, low + shift, high + shift, notify: false);
  }

  void _resetPriceAxis() {
    if (c.closed) return;
    _axisStartLayout = null;
    _clearAxisCrosshair();
    c.resetPriceScale();
  }

  void _startTimeDrag(_ChartLayout g) {
    _timeStartZoom = c.zoom;
    _timeStartPan = g.visiblePan;
    _timeWidth = math.max(_u(1), g.plot.width);
    _clearAxisCrosshair();
  }

  void _scaleTimeAxis(_ChartLayout g, double startZoom, double startPan,
      double delta, double width) {
    if (c.closed || !g.valid || !delta.isFinite) return;
    final exponent = (-3 * delta / math.max(_u(1), width)).clamp(-5.0, 5.0);
    final nextZoom =
        (startZoom * math.exp(exponent)).clamp(.15, 12.0).toDouble();
    // Scale around the rightmost visible candle. Do not change price zoom.
    final nextPan = startPan.clamp(0.0, g.maxPanFor(nextZoom)).toDouble();
    c.updateView(nextZoom, nextPan);
  }

  void _resetTimeAxis(_ChartLayout g) {
    if (c.closed) return;
    _clearAxisCrosshair();
    // Reset bar spacing but keep the current historical area in view.
    c.updateView(1, g.visiblePan.clamp(0.0, g.maxPanFor(1)).toDouble());
  }

  Widget _priceAxis(_ChartLayout g) => Positioned(
        left: g.plot.right,
        right: 0,
        top: g.plot.top,
        bottom: g.timeAxisHeight,
        child: _AxisDragRegion(
          key: ValueKey(
              (c, c.symbol, c.interval.label, c.type, g.uiUnit, 'price')),
          axis: Axis.vertical,
          onStart: (position) => _startAxisDrag(g, position),
          onDrag: (delta) {
            final snapshot = _axisStartLayout;
            if (snapshot != null) _scalePriceAxis(snapshot, _axisStartY, delta);
          },
          onReset: _resetPriceAxis,
          onScroll: (delta) => _scalePriceAxis(g, g.plot.height / 2, delta),
        ),
      );

  Widget _timeAxis(_ChartLayout g) => Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        height: g.timeAxisHeight,
        child: _AxisDragRegion(
          key: ValueKey(
              (c, c.symbol, c.interval.label, c.type, g.uiUnit, 'time')),
          axis: Axis.horizontal,
          onStart: (_) => _startTimeDrag(g),
          onDrag: (delta) => _scaleTimeAxis(
              g, _timeStartZoom, _timeStartPan, delta, _timeWidth),
          onReset: () => _resetTimeAxis(g),
          onScroll: (delta) =>
              _scaleTimeAxis(g, c.zoom, g.visiblePan, delta, g.plot.width),
        ),
      );

  void _startPlotDrag(Offset position, _ChartLayout g) {
    _moveStart = position;
    _start = null;
    _end = null;
    _moving = null;
    if (!g.valid || c.closed || !g.plot.contains(position)) return;
    if (c.drawingTool != null && !c.drawingsLocked) {
      _start = position;
      _end = position;
    } else if (!c.drawingsLocked) {
      final i = _hit(g, position);
      if (i != null) {
        _selected = i;
        _moving = c.drawings[i];
      }
    }
  }

  void _cancelPlotInteraction() {
    if (_start == null &&
        _end == null &&
        _moving == null &&
        _moveStart == null &&
        _crosshair == null) return;
    setState(() {
      _start = null;
      _end = null;
      _moving = null;
      _moveStart = null;
      _crosshair = null;
    });
  }

  void _updatePlotDrag(Offset position, Offset delta, _ChartLayout g) {
    if (!g.valid || c.closed) return;
    if (_start != null || _moving != null) {
      setState(() => _end = position);
      return;
    }
    _clearAxisCrosshair();
    // Read the controller's current zoom/pan, not a stale painted frame.
    final slot = g.slotFor(c.zoom);
    final maxPan = g.maxPanFor(c.zoom);
    final barsDelta = delta.dx / slot;
    final currentPan = c.pan.clamp(0.0, maxPan).toDouble();
    final nextPan = (currentPan + barsDelta).clamp(0.0, maxPan).toDouble();
    if (c.manualPriceRange != null && delta.dy != 0) {
      _shiftPriceRange(g, delta.dy / math.max(_u(1), g.plot.height));
    }
    c.updateView(c.zoom, nextPan);
    if (barsDelta > 0 && nextPan >= math.max(0.0, maxPan - 1)) {
      c.requestOlder();
    }
  }

  void _updatePlotPinch(
      Offset previous, Offset current, double ratio, _ChartLayout g) {
    if (!g.valid || c.closed || !ratio.isFinite || ratio <= 0) return;
    _clearAxisCrosshair();
    final oldZoom = c.zoom;
    final oldSlot = g.slotFor(oldZoom);
    final oldPan = c.pan.clamp(0.0, g.maxPanFor(oldZoom)).toDouble();
    final nextZoom = (oldZoom * ratio).clamp(.15, 12.0).toDouble();
    final nextSlot = g.slotFor(nextZoom);
    // Preserve the fractional candle under the fingers as their midpoint
    // moves. Incremental ratios also work when several pointer events arrive
    // before the next frame, or when a finger is lifted and added again.
    final nextPan = oldPan +
        (g.plot.right - previous.dx) / oldSlot -
        (g.plot.right - current.dx) / nextSlot;
    final dy = (current.dy - previous.dy) / math.max(_u(1), g.plot.height);
    // Horizontal pinch must not turn a manually scaled price axis back to auto.
    if (c.manualPriceRange != null && dy != 0) _shiftPriceRange(g, dy);
    c.updateView(
        nextZoom, nextPan.clamp(0.0, g.maxPanFor(nextZoom)).toDouble());
  }

  void _endPlotGesture(_ChartLayout g) {
    if (_start != null) {
      unawaited(_finishDrawing(g));
    } else if (_moving != null &&
        _selected != null &&
        _end != null &&
        _moveStart != null) {
      final d = _moving!;
      final dt = g.timeAt(_end!.dx) - g.timeAt(_moveStart!.dx);
      final dp = g.priceAt(_end!.dy) - g.priceAt(_moveStart!.dy);
      final index = _selected!;
      // Only move the object that this drag originally selected.
      if (identical(c.drawings[index], d) && !c.drawingsLocked) {
        final moved = ChartDrawing(
            d.kind, d.t1 + dt, d.p1 + dp, d.t2 + dt, d.p2 + dp,
            text: d.text);
        c.replaceDrawing(index, moved);
        if (mounted) setState(() => _selectedDrawing = moved);
      }
    }
    _moving = null;
    _end = null;
    _moveStart = null;
  }

  Widget _buildPlot(_ChartLayout g, Color background, Color fg) => Stack(
        children: [
          Positioned.fill(
              child: CustomPaint(
            painter: _TradingPainter(c, g, background, fg,
                crosshair: _crosshair,
                preview: _start != null &&
                        _end != null &&
                        c.drawingTool != null &&
                        g.valid
                    ? _drawing(g, _start!, _end!, c.drawingTool!)
                    : null,
                selected: _selected),
            size: Size.infinite,
          )),
          // Only the candle plotting area owns these pointers. The time and
          // price axes below remain independent, and the toolbar is unaffected.
          if (g.valid)
            Positioned.fromRect(
              rect: g.plot,
              child: _PlotGestureRegion(
                key: ValueKey(
                    (c, c.symbol, c.interval.label, c.type, g.uiUnit, 'plot')),
                onTap: (p) {
                  if (c.closed) return;
                  final position = g.plot.topLeft + p;
                  if (c.drawingTool != null && !c.drawingsLocked) {
                    _start = position;
                    _end = position;
                    unawaited(_finishDrawing(g));
                  } else {
                    setState(() {
                      _selected = _hit(g, position);
                      _crosshair = null;
                    });
                  }
                },
                onDragStart: (p) => _startPlotDrag(g.plot.topLeft + p, g),
                onDragUpdate: (p, delta) =>
                    _updatePlotDrag(g.plot.topLeft + p, delta, g),
                onDragEnd: () {
                  if (!c.closed) _endPlotGesture(g);
                },
                onCancel: _cancelPlotInteraction,
                onPinchStart: _cancelPlotInteraction,
                onPinchUpdate: (previous, current, ratio) => _updatePlotPinch(
                    g.plot.topLeft + previous,
                    g.plot.topLeft + current,
                    ratio,
                    g),
                crosshairEnabled:
                    c.settings['crosshair'] == true && c.drawingTool == null,
                onCrosshair: (p) {
                  if (c.closed ||
                      c.settings['crosshair'] != true ||
                      c.drawingTool != null) return;
                  final position = g.plot.topLeft + p;
                  setState(() => _crosshair = Offset(
                      position.dx
                          .clamp(g.plot.left, g.plot.right - _u(.01))
                          .toDouble(),
                      position.dy
                          .clamp(g.plot.top, g.plot.bottom - _u(.01))
                          .toDouble()));
                },
              ),
            ),
          if (g.valid &&
              (c.settings['showPositions'] == true ||
                  c.settings['showOrders'] == true) &&
              c.replayEnd == null)
            ..._positionOverlays(g, background, fg),
          // A separate hit-test region above the chart body, not another gesture
          // recognizer on the same widget. The axis never starts a drawing or pan.
          if (g.valid && c.settings['priceScale'] == true) _priceAxis(g),
          if (g.valid) _timeAxis(g),
          if (c.error != null && g.count > 0)
            Positioned(
                left: SizeConfig.ui(3),
                bottom: g.timeAxisHeight + _u(2),
                child: TextButton.icon(
                  onPressed: c.requestHistory,
                  icon: Icon(Icons.refresh, size: SizeConfig.ui(14)),
                  label: Text(Language.t('retry', 'Retry')),
                  style: TextButton.styleFrom(foregroundColor: Appcolor.greeen),
                )),
          if (c.loading && g.count == 0)
            Center(
                child:
                    CircularProgressIndicator(strokeWidth: SizeConfig.ui(2))),
          if (c.error != null && g.count == 0)
            Center(
              child: Padding(
                padding: EdgeInsets.all(SizeConfig.ui(16)),
                child: Container(
                  constraints: BoxConstraints(maxWidth: SizeConfig.ui(320)),
                  padding: EdgeInsets.symmetric(
                    horizontal: SizeConfig.ui(22),
                    vertical: SizeConfig.ui(20),
                  ),
                  decoration: BoxDecoration(
                    color: Appcolor.surfaceColor,
                    borderRadius: BorderRadius.circular(SizeConfig.ui(14)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        Language.t(
                          'chartHistoryUnavailable',
                          'Chart data could not be loaded',
                        ),
                        textAlign: TextAlign.center,
                        style: FontUtil.GetStyle(
                          fontSize: FontUtil.fontSize14,
                          color: Appcolor.grey1,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: SizeConfig.ui(5)),
                      Text(
                        Language.t(
                          'chartHistoryRetryHint',
                          'Please try again in a moment.',
                        ),
                        textAlign: TextAlign.center,
                        style: FontUtil.GetStyle(
                          fontSize: FontUtil.fontSize12,
                          color: Appcolor.grey2,
                        ),
                      ),
                      SizedBox(height: SizeConfig.ui(16)),
                      ElevatedButton(
                        onPressed: c.requestHistory,
                        child: Text(
                          Language.t('retry', 'Retry'),
                          style: FontUtil.GetStyle(
                            fontSize: FontUtil.fontSize12,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Appcolor.greeen1,
                          foregroundColor: Colors.white,
                          minimumSize: Size(0, SizeConfig.ui(30)),
                          padding: EdgeInsets.symmetric(
                            horizontal: SizeConfig.ui(16),
                            vertical: SizeConfig.ui(3),
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(SizeConfig.ui(9)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (c.loadingOlder)
            Positioned(
                left: SizeConfig.ui(8),
                top: SizeConfig.ui(4),
                child: SizedBox(
                    width: SizeConfig.ui(14),
                    height: SizeConfig.ui(14),
                    child: CircularProgressIndicator(
                        strokeWidth: SizeConfig.ui(2)))),
          if (!c.loading && g.count == 0 && c.error == null)
            Center(
                child: Text('Waiting for available price data',
                    style:
                        TextStyle(color: fg, fontSize: SizeConfig.font(11)))),
        ],
      );

  List<Widget> _positionOverlays(
    _ChartLayout g,
    Color background,
    Color foreground,
  ) {
    final pendingOrders = <({
      Map<String, dynamic> order,
      String id,
      String side,
      String orderType,
      String lots,
      double entry,
      double y
    })>[];
    final positions = <({
      Map<String, dynamic> order,
      String id,
      String side,
      String lots,
      double entry,
      double profit,
      double y
    })>[];
    for (final order in c.orders) {
      if ('${order['S']}' != c.symbol) continue;
      final type = '${order['T']}'.toUpperCase();
      final isPosition = type == 'B' || type == 'S';
      final isPending = const ['BL', 'BS', 'SL', 'SS'].contains(type);
      if (!(isPosition && c.settings['showPositions'] == true ||
          isPending && c.settings['showOrders'] == true)) continue;
      final entry = _tradeNumber(order['P']);
      if (entry == null || entry <= 0) continue;
      final y = g.y(entry);
      if (!y.isFinite || y < g.plot.top || y > g.plot.bottom) continue;
      final id = '${order['ID'] ?? ''}'.trim();
      final lots = '${order['L'] ?? ''}'.trim();
      if (isPending) {
        pendingOrders.add((
          order: order,
          id: id,
          side: type.startsWith('B') ? 'BUY' : 'SELL',
          orderType: _pendingOrderName(type),
          lots: lots,
          entry: entry,
          y: y,
        ));
        continue;
      }
      positions.add((
        order: order,
        id: id,
        side: type == 'B' ? 'BUY' : 'SELL',
        lots: lots,
        entry: entry,
        profit: _tradeNumber(order['PT']) ?? 0,
        y: y,
      ));
    }
    positions.sort((a, b) => a.y.compareTo(b.y));

    // Spread overlapping labels while each colored line remains at the exact
    // live entry price. This keeps multiple positions readable at one level.
    final centers = <double>[];
    final labelStep = _u(31);
    for (var i = 0; i < positions.length; i++) {
      centers.add(i == 0
          ? positions[i].y
          : math.max(positions[i].y, centers[i - 1] + labelStep).toDouble());
    }
    if (centers.isNotEmpty) {
      final overflow = centers.last - (g.plot.bottom - _u(16));
      if (overflow > 0) {
        for (var i = 0; i < centers.length; i++) {
          centers[i] -= overflow;
        }
      }
    }

    final isDark =
        ThemeData.estimateBrightnessForColor(background) == Brightness.dark;
    final cardColor = isDark ? const Color(0xff242833) : Colors.white;
    final result = <Widget>[];
    pendingOrders.sort((a, b) => a.y.compareTo(b.y));
    for (final pending in pendingOrders) {
      final pendingKey = 'pending:${pending.id}';
      final expanded =
          pending.id.isNotEmpty && _expandedPositionId == pendingKey;
      final color = pending.side == 'BUY' ? Appcolor.greeen1 : Appcolor.red;
      final availableWidth = math.max(0.0, g.plot.width - _u(12)).toDouble();
      final pillWidth = _tagWidth(
        '${pending.side} ${pending.orderType} ${pending.lots}',
        availableWidth,
        expanded: expanded,
      );
      final pillTop = (pending.y - _u(14.5))
          .clamp(g.plot.top, math.max(g.plot.top, g.plot.bottom - _u(29)))
          .toDouble();

      if (expanded) {
        final gap = _u(7);
        final popupHeight = _u(66);
        final popupWidth = math
            .min(_u(154), math.max(0.0, availableWidth - pillWidth - gap))
            .toDouble();
        final groupWidth = pillWidth + gap + popupWidth;
        final groupLeft = g.plot.left + (g.plot.width - groupWidth) / 2;
        final popupTop = (pending.y - popupHeight - _u(9))
            .clamp(
                g.plot.top, math.max(g.plot.top, g.plot.bottom - popupHeight))
            .toDouble();
        result.add(AnimatedPositioned(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          left: groupLeft,
          top: pillTop,
          width: pillWidth,
          height: SizeConfig.ui(29),
          child: _pendingOrderPill(pending, color, pillWidth, expanded: true),
        ));
        result.add(AnimatedPositioned(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          left: groupLeft + pillWidth + gap,
          top: popupTop,
          width: popupWidth,
          height: popupHeight,
          child: Material(
            color: cardColor,
            elevation: SizeConfig.ui(5),
            shadowColor: Colors.black.withOpacity(.24),
            borderRadius: BorderRadius.circular(SizeConfig.ui(12)),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                SizeConfig.ui(9),
                SizeConfig.ui(7),
                SizeConfig.ui(9),
                SizeConfig.ui(7),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Order #${pending.id}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: foreground,
                          fontSize: SizeConfig.font(10),
                          fontWeight: FontWeight.w700)),
                  SizedBox(height: SizeConfig.ui(3)),
                  Text('${pending.side} ${pending.orderType} ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â¦ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· ${pending.lots}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isDark
                            ? const Color(0xffc4c9d4)
                            : const Color(0xff697386),
                        fontSize: SizeConfig.font(9),
                      )),
                  const Spacer(),
                  Text('Price  ${pending.entry.toStringAsFixed(c.digits)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isDark
                            ? const Color(0xffc4c9d4)
                            : const Color(0xff697386),
                        fontSize: SizeConfig.font(9),
                      )),
                ],
              ),
            ),
          ),
        ));
      } else {
        result.add(AnimatedPositioned(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          left: g.plot.left + (g.plot.width - pillWidth) / 2,
          top: pillTop,
          width: pillWidth,
          height: SizeConfig.ui(29),
          child: _pendingOrderPill(pending, color, pillWidth, expanded: false),
        ));
      }
    }

    for (var i = 0; i < positions.length; i++) {
      final position = positions[i];
      final color = position.side == 'BUY' ? Appcolor.greeen1 : Appcolor.red;
      final positionKey = 'position:${position.id}';
      final expanded =
          _expandedPositionId == positionKey && position.id.isNotEmpty;
      final lineY = position.y;
      result.add(Positioned(
        left: g.plot.left,
        top: lineY - _u(1),
        width: g.plot.width,
        height: SizeConfig.ui(2),
        child: IgnorePointer(
          child: CustomPaint(painter: _PositionPriceLinePainter(color)),
        ),
      ));

      final availableWidth = math.max(0.0, g.plot.width - _u(12)).toDouble();
      final pillWidth = _tagWidth(
        '${position.side} ${position.lots} ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â¦ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· ${position.profit > 0 ? '+' : ''}${position.profit.toStringAsFixed(2)}',
        availableWidth,
        expanded: expanded,
      );
      if (expanded) {
        // Keep the order pill attached to its price line and show its details
        // in a separate compact popover, matching the chart's reference UI.
        final gap = _u(7);
        final popupHeight = _u(76);
        final popupWidth = math
            .min(_u(154), math.max(0.0, availableWidth - pillWidth - gap))
            .toDouble();
        final groupWidth = pillWidth + gap + popupWidth;
        final groupLeft = g.plot.left + (g.plot.width - groupWidth) / 2;
        final pillTop = (lineY - _u(14.5))
            .clamp(g.plot.top, math.max(g.plot.top, g.plot.bottom - _u(29)))
            .toDouble();
        final popupTop = (lineY - popupHeight - _u(9))
            .clamp(
                g.plot.top, math.max(g.plot.top, g.plot.bottom - popupHeight))
            .toDouble();

        result.add(AnimatedPositioned(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          left: groupLeft,
          top: pillTop,
          width: pillWidth,
          height: SizeConfig.ui(29),
          child: _positionPill(position, color, pillWidth, expanded: true),
        ));
        result.add(AnimatedPositioned(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          left: groupLeft + pillWidth + gap,
          top: popupTop,
          width: popupWidth,
          height: popupHeight,
          child: Material(
            color: cardColor,
            elevation: SizeConfig.ui(5),
            shadowColor: Colors.black.withOpacity(.24),
            borderRadius: BorderRadius.circular(SizeConfig.ui(12)),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                SizeConfig.ui(9),
                SizeConfig.ui(7),
                SizeConfig.ui(9),
                SizeConfig.ui(7),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Position #${position.id}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: foreground,
                          fontSize: SizeConfig.font(10),
                          fontWeight: FontWeight.w700)),
                  SizedBox(height: SizeConfig.ui(3)),
                  Text('Price  ${position.entry.toStringAsFixed(c.digits)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isDark
                            ? const Color(0xffc4c9d4)
                            : const Color(0xff697386),
                        fontSize: SizeConfig.font(9),
                      )),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    height: SizeConfig.ui(27),
                    child: FilledButton(
                      onPressed: position.id.isEmpty ||
                              _closingPositionIds.contains(position.id)
                          ? null
                          : () =>
                              _closeChartPosition(position.order, position.id),
                      style: FilledButton.styleFrom(
                        backgroundColor: Appcolor.red,
                        disabledBackgroundColor: Appcolor.red.withOpacity(.55),
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                          SizeConfig.ui(14),
                        )),
                      ),
                      child: _closingPositionIds.contains(position.id)
                          ? SizedBox(
                              width: SizeConfig.ui(13),
                              height: SizeConfig.ui(13),
                              child: CircularProgressIndicator(
                                  strokeWidth: SizeConfig.ui(2),
                                  color: Colors.white))
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                  // Icon(Icons.close, size: 13, color: Colors.white),
                                  // SizedBox(width: 3),
                                  Text('Close',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontSize: SizeConfig.font(9),
                                          fontWeight: FontWeight.w700)),
                                ]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ));
      } else {
        final pillTop = (centers[i] - _u(14.5))
            .clamp(g.plot.top, math.max(g.plot.top, g.plot.bottom - _u(29)))
            .toDouble();
        result.add(AnimatedPositioned(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          left: g.plot.left + (g.plot.width - pillWidth) / 2,
          top: pillTop,
          width: pillWidth,
          height: SizeConfig.ui(29),
          child: _positionPill(position, color, pillWidth, expanded: false),
        ));
      }
    }
    return result;
  }

  Widget _positionPill(
    ({
      Map<String, dynamic> order,
      String id,
      String side,
      String lots,
      double entry,
      double profit,
      double y
    }) position,
    Color color,
    double width, {
    required bool expanded,
  }) =>
      Material(
        color: color,
        elevation: SizeConfig.ui(3),
        shadowColor: color.withOpacity(.32),
        borderRadius: BorderRadius.circular(SizeConfig.ui(18)),
        child: InkWell(
          borderRadius: BorderRadius.circular(SizeConfig.ui(18)),
          onTap: position.id.isEmpty
              ? null
              : () => setState(() {
                    _expandedPositionId =
                        expanded ? null : 'position:${position.id}';
                  }),
          child: SizedBox(
            width: width,
            height: _u(expanded ? 38 : 27),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: SizeConfig.ui(9)),
              child: Row(children: [
                Expanded(
                  child: FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${position.side} ${position.lots} ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â¦ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· ${position.profit > 0 ? '+' : ''}${position.profit.toStringAsFixed(2)}',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: SizeConfig.font(10),
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                Icon(
                  expanded ? Icons.close : Icons.expand_more,
                  color: Colors.white,
                  size: _u(expanded ? 14 : 18),
                ),
              ]),
            ),
          ),
        ),
      );

  Widget _pendingOrderPill(
    ({
      Map<String, dynamic> order,
      String id,
      String side,
      String orderType,
      String lots,
      double entry,
      double y
    }) order,
    Color color,
    double width, {
    required bool expanded,
  }) =>
      Material(
        color: color,
        elevation: SizeConfig.ui(3),
        shadowColor: color.withOpacity(.32),
        borderRadius: BorderRadius.circular(SizeConfig.ui(18)),
        child: InkWell(
          borderRadius: BorderRadius.circular(SizeConfig.ui(18)),
          onTap: order.id.isEmpty
              ? null
              : () => setState(() {
                    _expandedPositionId =
                        expanded ? null : 'pending:${order.id}';
                  }),
          child: SizedBox(
            width: width,
            height: SizeConfig.ui(29),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: SizeConfig.ui(9)),
              child: Row(children: [
                Expanded(
                  child: FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${order.side} ${order.orderType} ${order.lots}',
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: SizeConfig.font(10),
                          fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                Icon(
                  expanded ? Icons.close : Icons.expand_more,
                  color: Colors.white,
                  size: _u(expanded ? 14 : 18),
                ),
              ]),
            ),
          ),
        ),
      );

  double _tagWidth(String label, double availableWidth,
      {required bool expanded}) {
    if (availableWidth <= 0) return 0;
    final textStyle = TextStyle(
      fontSize: SizeConfig.font(10),
      fontWeight: FontWeight.w700,
    );
    final textPainter = TextPainter(
      text: TextSpan(text: label, style: textStyle),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final iconWidth = _u(expanded ? 14 : 18);
    // The tag should grow with the live label (especially changing P/L digits).
    // Keep a small safety allowance for font rounding, then clamp only to the
    // actual chart plot width so the complete value can be shown whenever it fits.
    final measuredWidth = textPainter.width + _u(18) + iconWidth + _u(10);
    textPainter.dispose();
    final minimumWidth = math.min(_u(64), availableWidth);
    return math
        .min(availableWidth, math.max(minimumWidth, measuredWidth))
        .toDouble();
  }

  Future<void> _closeChartPosition(
      Map<String, dynamic> order, String id) async {
    if (_closingPositionIds.contains(id)) return;
    final side = '${order['T']}'.toUpperCase();
    final closePrice = side == 'B' ? c.bid : c.ask;
    if (closePrice == null || closePrice <= 0) {
      _showPositionMessage('Waiting for a live price to close this position.');
      return;
    }
    setState(() => _closingPositionIds.add(id));
    try {
      final response =
          await c.callback.closeChartPosition(order, closePrice: closePrice);
      if (!mounted) return;
      if (response == 'Position closed') {
        setState(() => _expandedPositionId = null);
        _showPositionMessage('Position closed.');
        c.callback.pageNavigation(2);
      } else {
        _showPositionMessage(response?.trim().isNotEmpty == true
            ? response!.trim()
            : 'Could not close this position. Please try again.');
      }
    } catch (error) {
      if (mounted)
        _showPositionMessage('Could not close this position: $error');
    } finally {
      if (mounted) setState(() => _closingPositionIds.remove(id));
    }
  }

  void _showPositionMessage(String message) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    return AnimatedBuilder(
      animation: c,
      builder: (ctx, _) {
        SizeConfig.bind(ctx);

        final background = _hex(c.settings['background'], Appcolor.bgColor);
        final fg =
            ThemeData.estimateBrightnessForColor(background) == Brightness.dark
                ? const Color(0xffb9bfce)
                : const Color(0xff626e89);
        final panels = c.studies.where((x) => !x.overlay).toList();
        return ColoredBox(
            color: background,
            child: Column(children: [
              if (widget.showToolbar) Obx(_toolbar),
              if (c.replayEnd != null) _replay(),
              if (c.drawingTool != null)
                SizedBox(
                    height: SizeConfig.ui(20),
                    child: Row(children: [
                      Expanded(
                          child: Text(
                              '${_tools[c.drawingTool] ?? c.drawingTool}: drag or tap on chart',
                              style: TextStyle(
                                color: fg,
                                fontSize: SizeConfig.font(10),
                              ))),
                      InkWell(
                          onTap: () => c.setDrawingTool(null),
                          child: Icon(Icons.close,
                              size: SizeConfig.ui(16), color: fg)),
                    ])),
              // Mask only the rapidly repainted chart canvas in Clarity recordings.
              // The toolbar remains recordable and the chart remains visible in the app.
              // Keep the capture boundary inside the mask for local chart image export.
              Expanded(
                  child: _ReleaseClarityMask(
                      child: RepaintBoundary(
                          key: _capture,
                          child: LayoutBuilder(
                            builder: (ctx, constraints) {
                              SizeConfig.bind(ctx);

                              final hasVolume =
                                  (c.settings['volumeCount'] as int? ?? 0) >
                                          0 &&
                                      c.displayBars
                                          .any((bar) => bar.volume != null);
                              final volumeCount = hasVolume
                                  ? (c.settings['volumeCount'] as int)
                                      .clamp(0, 5)
                                      .toInt()
                                  : 0;
                              final defaultPanelHeight =
                                  panels.isEmpty && volumeCount == 0
                                      ? 0.0
                                      : math
                                          .min(
                                            constraints.maxHeight * .38,
                                            panels.length * _u(80) +
                                                volumeCount * _u(52),
                                          )
                                          .toDouble();
                              final indicatorHeight = panels.isEmpty
                                  ? 0.0
                                  : widget.indicatorPanelHeight ??
                                      math
                                          .min(panels.length * _u(80),
                                              defaultPanelHeight)
                                          .toDouble();
                              final volumeHeight = widget.fixedPlotHeight !=
                                      null
                                  ? (volumeCount == 0
                                      ? 0.0
                                      : volumeCount * _u(52))
                                  : math
                                      .max(0.0,
                                          defaultPanelHeight - indicatorHeight)
                                      .toDouble();
                              final panelHeight = widget.fixedPlotHeight != null
                                  ? indicatorHeight + volumeHeight
                                  : defaultPanelHeight;
                              final indicatorRowHeight = panels.isEmpty
                                  ? 0.0
                                  : indicatorHeight / panels.length;
                              final scrollIndicatorPanels = widget.scope ==
                                      ChartIndicatorScope.newOrder ||
                                  widget.scope ==
                                      ChartIndicatorScope.multipleCharts ||
                                  widget.scope.isFullChart;
                              final volumeRowHeight = volumeCount == 0
                                  ? 0.0
                                  : volumeHeight / volumeCount;
                              final showDrawingRail =
                                  widget.showDrawingToolbar &&
                                      _isDrawingRailOpen;
                              final hasViewChanges =
                                  (c.zoom - 1).abs() > 0.0001 ||
                                      c.pan.abs() > 0.0001 ||
                                      (c.priceZoom - 1).abs() > 0.0001 ||
                                      c.priceOffset.abs() > 0.0001 ||
                                      c.manualPriceRange != null;
                              final drawingRailWidth = _u(48);
                              return TweenAnimationBuilder<double>(
                                tween: Tween<double>(
                                    end: showDrawingRail
                                        ? drawingRailWidth
                                        : 0.0),
                                duration: const Duration(milliseconds: 220),
                                curve: Curves.easeInOutCubic,
                                builder: (context, animatedRailWidth, _) {
                                  SizeConfig.bind(context);

                                  final g = _ChartLayout(
                                    c,
                                    Size(constraints.maxWidth,
                                        constraints.maxHeight - panelHeight),
                                  );
                                  return Stack(fit: StackFit.expand, children: [
                                    Column(children: [
                                      Expanded(
                                          child: _buildPlot(g, background, fg)),
                                      if (indicatorHeight > 0)
                                        SizedBox(
                                            height: indicatorHeight,
                                            child: ListView.builder(
                                              itemCount: panels.length,
                                              itemExtent: scrollIndicatorPanels
                                                  ? _u(80)
                                                  : null,
                                              physics: scrollIndicatorPanels
                                                  ? const ClampingScrollPhysics()
                                                  : const NeverScrollableScrollPhysics(),
                                              itemBuilder: (ctx, i) {
                                                SizeConfig.bind(ctx);

                                                final panel = CustomPaint(
                                                  painter: _IndicatorPainter(
                                                    c,
                                                    panels[i],
                                                    fg,
                                                    background,
                                                    g,
                                                  ),
                                                  size: Size.infinite,
                                                );
                                                return scrollIndicatorPanels
                                                    ? panel
                                                    : SizedBox(
                                                        height:
                                                            indicatorRowHeight,
                                                        child: panel);
                                              },
                                            )),
                                      if (volumeHeight > 0)
                                        SizedBox(
                                            height: volumeHeight,
                                            child: Column(
                                              children: List.generate(
                                                  volumeCount,
                                                  (_) => SizedBox(
                                                        height: volumeRowHeight,
                                                        child: CustomPaint(
                                                            painter:
                                                                _VolumePainter(
                                                                    c,
                                                                    fg,
                                                                    background,
                                                                    g),
                                                            size:
                                                                Size.infinite),
                                                      )),
                                            )),
                                    ]),
                                    if (animatedRailWidth > _u(.1))
                                      Positioned(
                                        left: 0,
                                        top: 0,
                                        bottom: 0,
                                        child: SizedBox(
                                          width: animatedRailWidth,
                                          child: ClipRect(
                                            child: Align(
                                              alignment: Alignment.centerLeft,
                                              widthFactor: (animatedRailWidth /
                                                      drawingRailWidth)
                                                  .clamp(0.0, 1.0),
                                              child: SizedBox(
                                                width: drawingRailWidth,
                                                child: _drawingToolbar(
                                                    background, fg,
                                                    showToggle: widget.scope ==
                                                            ChartIndicatorScope
                                                                .newOrder ||
                                                        widget.scope
                                                            .isFullChart ||
                                                        widget.scope ==
                                                            ChartIndicatorScope
                                                                .standalone,
                                                    pinActionsAtBottom: widget
                                                            .pinDrawingActionsAtBottom &&
                                                        widget
                                                            .scope.isFullChart),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    if (widget.showDrawingToolbar &&
                                        !_isDrawingRailOpen &&
                                        (widget.scope.isFullChart ||
                                            widget.scope ==
                                                ChartIndicatorScope
                                                    .standalone ||
                                            !widget.showToolbar &&
                                                widget.drawingToolsOpen ==
                                                    null))
                                      Positioned(
                                          left: 0,
                                          top: widget.scope.isFullChart
                                              ? math.max(
                                                  0.0,
                                                  (constraints.maxHeight -
                                                          _u(34)) /
                                                      2)
                                              : _u(40),
                                          child: _drawingToolsToggle(
                                              width: 34, height: 34)),
                                    if ((widget.scope.isFullChart ||
                                            widget.scope ==
                                                ChartIndicatorScope
                                                    .multipleCharts ||
                                            widget.scope ==
                                                ChartIndicatorScope.newOrder) &&
                                        hasViewChanges)
                                      Positioned(
                                        left: 0,
                                        right: _isDrawingRailOpen ? 0 : _u(45),
                                        bottom: SizeConfig.ui(8),
                                        child: Center(
                                          child: Padding(
                                            padding: EdgeInsets.all(
                                              SizeConfig.ui(20),
                                            ),
                                            child: Tooltip(
                                              message: 'Reset view',
                                              child: Material(
                                                color:
                                                    background.withOpacity(.88),
                                                shape: CircleBorder(
                                                  side: BorderSide(
                                                      width: SizeConfig.ui(1),
                                                      color:
                                                          fg.withOpacity(.18)),
                                                ),
                                                child: InkWell(
                                                  customBorder:
                                                      const CircleBorder(),
                                                  onTap: () {
                                                    c.resetView();
                                                    if (_crosshair != null) {
                                                      setState(() =>
                                                          _crosshair = null);
                                                    }
                                                  },
                                                  child: SizedBox(
                                                    width: SizeConfig.ui(34),
                                                    height: SizeConfig.ui(34),
                                                    child: Icon(
                                                      Icons.refresh_rounded,
                                                      size: SizeConfig.ui(19),
                                                      color: fg,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ]);
                                },
                              );
                            },
                          )))),
            ]));
      },
    );
  }
}

/// Own the plot's pointer sequence instead of competing with a parent
/// Scrollable's one-finger drag recognizer. If the first finger is already
/// down when a second arrives, both are still available for pinch zoom.
class _PlotGestureRegion extends StatefulWidget {
  const _PlotGestureRegion(
      {super.key,
      required this.onTap,
      required this.onDragStart,
      required this.onDragUpdate,
      required this.onDragEnd,
      required this.onCancel,
      required this.onPinchStart,
      required this.onPinchUpdate,
      required this.crosshairEnabled,
      required this.onCrosshair});

  final ValueChanged<Offset> onTap, onDragStart, onCrosshair;
  final void Function(Offset position, Offset delta) onDragUpdate;
  final VoidCallback onDragEnd, onCancel, onPinchStart;
  final void Function(Offset previous, Offset current, double ratio)
      onPinchUpdate;
  final bool crosshairEnabled;

  @override
  State<_PlotGestureRegion> createState() => _PlotGestureRegionState();
}

enum _PlotGestureMode { pending, drag, pinch, crosshair }

class _PlotGestureRegionState extends State<_PlotGestureRegion> {
  final Map<int, Offset> _pointers = {};
  _PlotGestureMode _mode = _PlotGestureMode.pending;
  Offset _origin = Offset.zero, _previousFocal = Offset.zero;
  double _previousSpan = 0;
  bool _hadPinch = false;
  Timer? _hold;

  Offset get _focal {
    var sum = Offset.zero;
    for (final p in _pointers.values) {
      sum += p;
    }
    return sum / _pointers.length.toDouble();
  }

  double _span(Offset focal) {
    var sum = 0.0;
    for (final p in _pointers.values) {
      sum += (p - focal).distance;
    }
    return 2 * sum / _pointers.length;
  }

  // Adding/lifting a pointer changes the centroid and span even without
  // physical movement. Rebase here so those changes never cause zoom jumps.
  void _rebase() {
    _previousFocal = _focal;
    _previousSpan = _span(_previousFocal);
  }

  void _cancelHold() {
    _hold?.cancel();
    _hold = null;
  }

  void _down(PointerDownEvent event) {
    if ((event.buttons & kPrimaryButton) == 0 ||
        _pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.localPosition;
    _rebase();
    if (_pointers.length == 1) {
      _mode = _PlotGestureMode.pending;
      _hadPinch = false;
      _origin = event.localPosition;
      if (widget.crosshairEnabled) {
        _hold = Timer(kLongPressTimeout, () {
          _hold = null;
          if (!mounted ||
              _pointers.length != 1 ||
              _mode != _PlotGestureMode.pending ||
              !widget.crosshairEnabled) return;
          _mode = _PlotGestureMode.crosshair;
          widget.onCrosshair(_pointers.values.single);
        });
      }
      return;
    }
    _cancelHold();
    if (_mode != _PlotGestureMode.pinch) widget.onPinchStart();
    _mode = _PlotGestureMode.pinch;
    _hadPinch = true;
  }

  void _move(PointerMoveEvent event) {
    if (!_pointers.containsKey(event.pointer)) return;
    _pointers[event.pointer] = event.localPosition;
    final focal = _focal;
    if (_pointers.length >= 2) {
      final span = _span(focal);
      // An almost coincident pair of touches is not a stable zoom baseline.
      final ratio =
          _previousSpan >= _u(2) && span >= _u(2) ? span / _previousSpan : 1.0;
      final previous = _previousFocal;
      _previousFocal = focal;
      _previousSpan = span;
      widget.onPinchUpdate(previous, focal, ratio);
      return;
    }
    if (_mode == _PlotGestureMode.crosshair) {
      widget.onCrosshair(focal);
    } else if (_mode == _PlotGestureMode.pending) {
      if ((focal - _origin).distance < _u(6)) return;
      _cancelHold();
      _mode = _PlotGestureMode.drag;
      widget.onDragStart(_origin);
      widget.onDragUpdate(focal, focal - _origin);
    } else {
      widget.onDragUpdate(focal, focal - _previousFocal);
    }
    _previousFocal = focal;
  }

  void _up(PointerUpEvent event) {
    if (_pointers.remove(event.pointer) == null) return;
    _cancelHold();
    if (_pointers.isNotEmpty) {
      _rebase();
      // One remaining finger can pan, but cannot start a tap or drawing.
      _mode = _pointers.length >= 2
          ? _PlotGestureMode.pinch
          : _PlotGestureMode.drag;
      return;
    }
    final mode = _mode;
    final hadPinch = _hadPinch;
    _mode = _PlotGestureMode.pending;
    _hadPinch = false;
    if (hadPinch) return;
    if (mode == _PlotGestureMode.pending) {
      widget.onTap(event.localPosition);
    } else if (mode == _PlotGestureMode.drag) {
      widget.onDragEnd();
    }
    // A long press deliberately leaves the crosshair visible on release.
  }

  void _cancel(PointerCancelEvent event) {
    if (!_pointers.containsKey(event.pointer)) return;
    _cancelHold();
    _pointers.clear();
    _mode = _PlotGestureMode.pending;
    _hadPinch = false;
    widget.onCancel();
  }

  @override
  void dispose() {
    _cancelHold();
    _pointers.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: <Type, GestureRecognizerFactory>{
        EagerGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                () => EagerGestureRecognizer(), (_) {}),
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: _cancel,
        child: const SizedBox.expand(),
      ),
    );
  }
}

/// The chart can be inside a scrolling page. Claim only pointers which begin
/// in an axis strip, before the surrounding Scrollable wins the gesture arena.
/// The plot has its own separate multi-touch region.
class _AxisDragRegion extends StatefulWidget {
  const _AxisDragRegion(
      {super.key,
      required this.axis,
      required this.onStart,
      required this.onDrag,
      required this.onReset,
      required this.onScroll});

  final Axis axis;
  final ValueChanged<Offset> onStart;
  final VoidCallback onReset;
  final ValueChanged<double> onDrag, onScroll;

  @override
  State<_AxisDragRegion> createState() => _AxisDragRegionState();
}

class _AxisDragRegionState extends State<_AxisDragRegion> {
  int? _pointer;
  Offset? _origin, _lastTapPosition;
  Duration? _downTime, _lastTapTime;
  bool _dragged = false;

  void _down(PointerDownEvent event) {
    if (_pointer != null || (event.buttons & kPrimaryButton) == 0) return;
    _pointer = event.pointer;
    _origin = event.position;
    _downTime = event.timeStamp;
    _dragged = false;
    widget.onStart(event.localPosition);
  }

  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer || _origin == null) return;
    final movement = event.position - _origin!;
    if (!_dragged && movement.distance < _u(3)) return;
    _dragged = true;
    _lastTapTime = null;
    _lastTapPosition = null;
    widget.onDrag(widget.axis == Axis.vertical ? movement.dy : movement.dx);
  }

  void _clearPointer() {
    _pointer = null;
    _origin = null;
    _downTime = null;
    _dragged = false;
  }

  void _up(PointerUpEvent event) {
    if (event.pointer != _pointer) return;
    final tap = !_dragged &&
        _origin != null &&
        _downTime != null &&
        (event.position - _origin!).distance < _u(3) &&
        event.timeStamp - _downTime! <= kDoubleTapTimeout;
    if (tap) {
      final previous = _lastTapTime;
      final position = _lastTapPosition;
      if (previous != null &&
          position != null &&
          event.timeStamp - previous <= kDoubleTapTimeout &&
          (event.position - position).distance <= _u(24)) {
        _lastTapTime = null;
        _lastTapPosition = null;
        _clearPointer();
        widget.onReset();
        return;
      }
      _lastTapTime = event.timeStamp;
      _lastTapPosition = event.position;
    } else {
      _lastTapTime = null;
      _lastTapPosition = null;
    }
    _clearPointer();
  }

  void _cancel(PointerCancelEvent event) {
    if (event.pointer != _pointer) return;
    _lastTapTime = null;
    _lastTapPosition = null;
    _clearPointer();
  }

  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    return MouseRegion(
      cursor: widget.axis == Axis.vertical
          ? SystemMouseCursors.resizeUpDown
          : SystemMouseCursors.resizeLeftRight,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: <Type, GestureRecognizerFactory>{
          EagerGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                  () => EagerGestureRecognizer(), (_) {}),
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _down,
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: _cancel,
          onPointerSignal: (event) {
            if (event is PointerScrollEvent) {
              GestureBinding.instance.pointerSignalResolver.register(event,
                  (resolved) {
                if (!mounted || resolved is! PointerScrollEvent) return;
                final delta = resolved.scrollDelta;
                widget.onScroll(widget.axis == Axis.vertical
                    ? delta.dy
                    : (delta.dx.abs() > delta.dy.abs() ? delta.dx : delta.dy));
              });
            }
          },
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _ChartLayout {
  _ChartLayout(this.c, Size size) : uiUnit = _u(1) {
    data = c.replayEnd == null
        ? c.displayBars
        : c.displayBars
            .take(c.replayEnd!.clamp(0, c.displayBars.length).toInt())
            .toList();
    // Measure the same font used for the price labels. Reserve only the
    // actual label width, with 4px padding on either side.
    final showAxis = c.settings['priceScale'] == true;
    final reference = data.isEmpty ? (c.bid ?? 0.0) : data.last.close;
    base = reference;
    final priceSeed = c.type != 'columns' && c.settings['scale'] == 'percentage'
        ? '-0.00%'
        : c.type != 'columns' && c.settings['scale'] == 'indexed'
            ? '100.00'
            : reference.toStringAsFixed(c.digits);
    final seed = c.settings['symbolLabels'] == true
        ? '${c.symbol} $priceSeed'
        : priceSeed;
    final maxAxis =
        math.max(0.0, math.min(size.width * .30, size.width - u(12)));
    double fitAxis(double width) =>
        math.min(maxAxis, math.max(u(36), width + u(8)));
    var axis = showAxis ? fitAxis(_axisLabelWidth(seed)) : 0.0;
    _layout(size, axis);
    if (!showAxis || !valid) return;
    // Check the final range (including indicators and manual price zoom). Use
    // two bounded passes to avoid clipped labels when the integer width changes.
    for (var pass = 0; pass < 2; pass++) {
      final labelWidth = math.max(_axisLabelWidth(label(priceAt(plot.top))),
          _axisLabelWidth(label(priceAt(plot.bottom))));
      final live = c.replayEnd == null && c.type != 'columns' ? c.bid : null;
      final liveLabel = live == null
          ? ''
          : c.settings['symbolLabels'] == true
              ? '${c.symbol} ${label(live)}'
              : label(live);
      final liveWidth = live != null ? _axisLabelWidth(liveLabel) : 0.0;
      final needed = fitAxis(math.max(labelWidth, liveWidth));
      if (needed <= axis + u(.5)) break;
      axis = needed;
      _layout(size, axis);
      if (!valid) break;
    }
  }
  final NativeChartController c;
  final double uiUnit;
  double u(num value) => value.toDouble() * uiUnit;
  late Rect plot;
  late List<ChartBar> data;
  late int start, end;
  late double slot, rightIndex;
  double min = 0, max = 1, base = 1, visiblePan = 0;
  double get timeAxisHeight => u(24);
  bool valid = false;
  int get count => data.length;
  // Keep zoom tied to bar spacing. At maximum zoom two bars can fill the plot,
  // matching the expanding candle bodies used by TradingView-style charts.
  double slotFor(double zoom) =>
      math.max(u(.9), math.min(u(6) * zoom, plot.width / 2));
  // Match the HTML TradingView chart's DEFAULT_RIGHT_OFFSET (5 bars), so the
  // newest candle has the same breathing room before the price axis.
  static const double _defaultRightOffsetBars = 5.0;
  double maxPanFor(double zoom) => math.max(
      0.0, count + _defaultRightOffsetBars - plot.width / slotFor(zoom));
  bool get hasOhlc =>
      c.settings['ohlc'] == true || c.settings['barChange'] == true;
  bool get hasCountdown =>
      c.settings['countdown'] == true &&
      c.replayEnd == null &&
      c.interval.months == 0;
  bool get hasBidAsk =>
      c.settings['bidAskLabels'] == true &&
      c.bid != null &&
      c.ask != null &&
      c.replayEnd == null;
  double get headerHeight => u(
        math.max(
            9.0,
            2.0 +
                (hasOhlc ? 13 : 0) +
                (hasCountdown ? 12 : 0) +
                (hasBidAsk ? 12 : 0)),
      );

  void _layout(Size size, double axis) {
    valid = false;
    final bottom = size.height - timeAxisHeight;
    plot = Rect.fromLTRB(u(4), headerHeight, math.max(u(5), size.width - axis),
        math.max(headerHeight + u(1), bottom));
    slot = slotFor(c.zoom);
    visiblePan = c.pan.clamp(0.0, maxPanFor(c.zoom)).toDouble();
    rightIndex = data.length.toDouble() + _defaultRightOffsetBars - visiblePan;
    end = rightIndex.ceil().clamp(0, data.length).toInt();
    start = math.max(0, (rightIndex - plot.width / slot).floor());
    if (bottom <= headerHeight ||
        size.width <= u(5) ||
        data.isEmpty ||
        end <= start) return;
    final values = <double>[
      for (final b in data.sublist(start, end)) ...[b.high, b.low]
    ];
    for (final s in c.studies.where((x) => x.overlay)) {
      for (final v in s.series) {
        for (var i = start; i < end && i < v.values.length; i++) {
          final a = v.values[i];
          if (a != null && a.isFinite) values.add(a);
        }
      }
    }
    base = data[start].close;
    final transformed = values.map(convert).where((x) => x.isFinite).toList();
    if (transformed.isEmpty) return;
    final lo = transformed.reduce(math.min), hi = transformed.reduce(math.max);
    final mid = (lo + hi) / 2;
    final range =
        math.max((hi - lo) * 1.12, math.max(mid.abs() * .00001, 1e-9)) /
            c.priceZoom;
    min = mid - range / 2 + c.priceOffset * range;
    max = mid + range / 2 + c.priceOffset * range;
    final manual = c.manualPriceRange;
    if (manual != null) {
      final low = convert(manual.min), high = convert(manual.max);
      if (low.isFinite && high.isFinite && high > low) {
        min = low;
        max = high;
      }
    }
    valid = min.isFinite && max.isFinite && max > min;
  }

  double convert(double p) {
    if (c.type == 'columns') return p;
    switch (c.settings['scale']) {
      case 'log':
        return p > 0 ? math.log(p) : double.nan;
      case 'percentage':
        return base == 0 ? p : (p / base - 1) * 100;
      case 'indexed':
        return base == 0 ? p : p / base * 100;
      default:
        return p;
    }
  }

  double inverse(double v) {
    if (c.type == 'columns') return v;
    switch (c.settings['scale']) {
      case 'log':
        return math.exp(v);
      case 'percentage':
        return base == 0 ? v : base * (1 + v / 100);
      case 'indexed':
        return base == 0 ? v : base * v / 100;
      default:
        return v;
    }
  }

  double get minimumPriceSpan {
    final center = min + (max - min) / 2;
    final price = inverse(center);
    final tick = math.pow(10, -c.digits).toDouble();
    final step = (convert(price + tick) - convert(price)).abs();
    final safeStep = step.isFinite && step > 0 ? step : 1e-12;
    return math.max(safeStep * 2, math.max(center.abs() * 1e-14, 1e-14));
  }

  // Derive the tick interval from the actual label height, rather than a
  // fixed 38px target. This keeps intermediate price values visible when the
  // scale is dragged, while respecting the symbol's minimum price increment.
  List<({double y, String label})> priceMarks(double labelHeight) {
    final marks = <({double y, String label})>[];
    if (!valid || plot.height < labelHeight) return marks;
    final scale = c.settings['scale'];
    final logarithmic = c.type != 'columns' && scale == 'log';
    final relative =
        c.type != 'columns' && (scale == 'percentage' || scale == 'indexed');
    // Percentage/indexed labels display two decimals. Ordinary price labels
    // use the broker's symbol precision, not an arbitrary decimal count.
    final unit = relative ? .01 : math.pow(10, -c.digits).toDouble();
    final smallest = logarithmic ? minimumPriceSpan / 2 : unit;
    final gap = labelHeight + u(5);
    final desired = math.max((max - min) * gap / plot.height, smallest);
    if (!desired.isFinite || desired <= 0) return marks;
    final power =
        math.pow(10, (math.log(desired) / math.ln10).floor()).toDouble();
    if (!power.isFinite || power <= 0) return marks;
    final multiple = desired / power;
    final factor = multiple <= 1.000000001
        ? 1.0
        : multiple <= 2.000000001
            ? 2.0
            : multiple <= 2.500000001
                ? 2.5
                : multiple <= 5.000000001
                    ? 5.0
                    : 10.0;
    var step = power * factor;
    if (!logarithmic) {
      // Round up to a whole display increment, e.g. 0.00001 for EURAUD.
      final increments = step / unit;
      if (!increments.isFinite) return marks;
      step = math.max(1.0, (increments - 1e-9).ceilToDouble()) * unit;
    }
    if (!step.isFinite || step <= 0) return marks;
    final firstIndex = min / step - 1e-9;
    if (!firstIndex.isFinite) return marks;
    final first = firstIndex.ceilToDouble() * step;
    final seen = <String>{};
    double? previousY;
    for (var i = 0; i < 128; i++) {
      final value = first + i * step;
      if (value > max + step * 1e-8) break;
      final price = inverse(value);
      if (!price.isFinite) continue;
      final py = y(price);
      if (!py.isFinite ||
          py < plot.top + labelHeight / 2 ||
          py > plot.bottom - labelHeight / 2) continue;
      if (previousY != null && (py - previousY).abs() < labelHeight + u(1))
        continue;
      final text = label(price);
      if (seen.add(text)) {
        marks.add((y: py, label: text));
        previousY = py;
      }
    }
    // A narrow visible range or a short panel can contain no rounded tick.
    if (marks.isEmpty) {
      final price = inverse(min + (max - min) / 2);
      if (price.isFinite) marks.add((y: plot.center.dy, label: label(price)));
    }
    return marks;
  }

  // Prefer actual candle timestamps at calendar boundaries and round clock
  // intervals. Then fill the remaining space with smaller time marks. Using
  // measured label widths instead of a fixed pixel step makes the axis adapt
  // to both horizontal zoom and the width of a single/multiple chart.
  List<({double x, String label, Rect area})> timeMarks() {
    final marks = <({double x, String label, Rect area})>[];
    if (!valid || plot.width < u(1)) return marks;
    final zone = c.settings['timezone'] as String;
    final candidates =
        <({int index, int priority, double x, String label, Rect area})>[];
    final widths = <String, double>{};
    final digitPattern = RegExp(r'[0-9]');
    DateTime? previous =
        start > 0 ? _chartDate(data[start - 1].time, zone) : null;
    int? lastVisibleStamp;
    final seen = <String>{};
    for (var i = start; i < end; i++) {
      final px = x(i);
      final raw = data[i].time;
      final d = _chartDate(raw, zone);
      final prior = previous;
      previous = d;
      if (px < plot.left || px > plot.right) continue;
      // Non-time-based chart types can contain multiple bricks with the same
      // timestamp. Never invent intermediate timestamps for those bricks.
      final stamp = raw.millisecondsSinceEpoch;
      if (stamp == lastVisibleStamp) continue;
      lastVisibleStamp = stamp;
      final mark = _timeMark(d, prior, c.interval);
      final key = '${d.year}/${d.month}/${d.day}:${mark.label}';
      if (!seen.add(key)) continue;
      // All these labels are numeric; tabular figures make equal patterns
      // equal in width. Measure each pattern once per layout, not each bar.
      final pattern = mark.label.replaceAll(digitPattern, '0');
      final width =
          widths.putIfAbsent(pattern, () => _timeLabelWidth(mark.label));
      if (width + u(2) > plot.width) continue;
      final area = _timeLabelRect(plot, timeAxisHeight, px, width + u(2));
      candidates.add((
        index: i,
        priority: mark.priority,
        x: px,
        label: mark.label,
        area: area
      ));
    }
    candidates.sort((a, b) {
      final weight = b.priority.compareTo(a.priority);
      return weight != 0 ? weight : a.index.compareTo(b.index);
    });
    for (final candidate in candidates) {
      if (marks.any((mark) => mark.area.inflate(u(5)).overlaps(candidate.area)))
        continue;
      marks.add((x: candidate.x, label: candidate.label, area: candidate.area));
    }
    marks.sort((a, b) => a.x.compareTo(b.x));
    // If all visible candle centers are clipped by the plot boundaries, show
    // one real timestamp at the center rather than leaving the axis blank.
    if (marks.isEmpty) {
      final i = indexAt(plot.center.dx);
      final d = _chartDate(data[i].time, zone);
      final mark = _timeMark(d, null, c.interval);
      final width = _timeLabelWidth(mark.label) + u(2);
      if (width <= plot.width) {
        final px = x(i).clamp(plot.left, plot.right).toDouble();
        marks.add((
          x: px,
          label: mark.label,
          area: _timeLabelRect(plot, timeAxisHeight, px, width)
        ));
      }
    }
    return marks;
  }

  double x(int i) => plot.right - (rightIndex - i - .5) * slot;
  double y(double p) {
    final v = convert(p);
    if (!v.isFinite) return double.nan;
    final frac = (v - min) / (max - min);
    return c.settings['invert'] == true
        ? plot.top + frac * plot.height
        : plot.bottom - frac * plot.height;
  }

  double priceAt(double y) {
    final f = (y - plot.top) / plot.height;
    return inverse(
        min + (c.settings['invert'] == true ? f : 1 - f) * (max - min));
  }

  int indexAt(double x) => (rightIndex - (plot.right - x) / slot)
      .floor()
      .clamp(start, math.max(start, end - 1))
      .toInt();
  int timeAt(double x) => data.isEmpty
      ? 0
      : data[indexAt(x).clamp(0, data.length - 1).toInt()]
          .time
          .millisecondsSinceEpoch;
  double timeX(int t) {
    if (data.isEmpty) return plot.left;
    var low = 0, high = data.length - 1;
    while (low < high) {
      final mid = (low + high) ~/ 2;
      if (data[mid].time.millisecondsSinceEpoch < t)
        low = mid + 1;
      else
        high = mid;
    }
    if (low > 0 &&
        (data[low - 1].time.millisecondsSinceEpoch - t).abs() <
            (data[low].time.millisecondsSinceEpoch - t).abs()) low--;
    return x(low);
  }

  Offset point(int t, double p) => Offset(timeX(t), y(p));
  String label(double p) {
    if (c.type == 'columns') return p.toStringAsFixed(c.digits);
    final v = convert(p);
    return c.settings['scale'] == 'percentage'
        ? '${v.toStringAsFixed(2)}%'
        : c.settings['scale'] == 'indexed'
            ? v.toStringAsFixed(2)
            : p.toStringAsFixed(c.digits);
  }
}

TextStyle _axisLabelStyle(Color color) => FontUtil.GetStyle(
      color: color,
      fontSize: 11,
      fontWeight: FontWeight.normal,
    ).copyWith(fontFeatures: const [ui.FontFeature.tabularFigures()]);

double _axisLabelWidth(String value) {
  final tp = TextPainter(
      text: TextSpan(text: value, style: _axisLabelStyle(Colors.black)),
      textDirection: TextDirection.ltr,
      maxLines: 1)
    ..layout();
  final width = tp.width;
  tp.dispose();
  return width;
}

// Shared text height for regular marks, the live price, and the crosshair.
double _axisLabelHeight() {
  final tp = TextPainter(
      text: TextSpan(text: '0123456789', style: _axisLabelStyle(Colors.black)),
      textDirection: TextDirection.ltr,
      maxLines: 1)
    ..layout();
  final height = math.max(_u(16), tp.height + _u(4));
  tp.dispose();
  return height;
}

Rect _axisBadgeRect(Rect plot, double width, double y, double height) {
  final h = math.min(height, plot.height);
  final center = y.clamp(plot.top + h / 2, plot.bottom - h / 2).toDouble();
  return Rect.fromLTWH(plot.right, center - h / 2, width - plot.right, h);
}

Color _studySeriesColor(
    IndicatorResult study, IndicatorSeries series, int index) {
  if (study.name == 'Bollinger Bands') {
    switch (series.label.toLowerCase()) {
      case 'upper':
      case 'lower':
        return const Color(0xff6574d9);
      case 'middle':
        return const Color(0xffdf6472);
    }
  }
  return _studyColors[index % _studyColors.length];
}

void _paintBollingerFill(Canvas canvas, _ChartLayout g, IndicatorResult study) {
  if (study.name != 'Bollinger Bands') return;
  IndicatorSeries? upper, lower;
  for (final series in study.series) {
    switch (series.label.toLowerCase()) {
      case 'upper':
        upper = series;
        break;
      case 'lower':
        lower = series;
        break;
    }
  }
  if (upper == null || lower == null) return;

  final upperPoints = <Offset>[];
  final lowerPoints = <Offset>[];
  for (var i = g.start; i < g.end; i++) {
    if (i >= upper.values.length || i >= lower.values.length) continue;
    final u = upper.values[i], l = lower.values[i];
    if (u == null || l == null || !u.isFinite || !l.isFinite) {
      _drawBollingerFillSegment(canvas, upperPoints, lowerPoints);
      upperPoints.clear();
      lowerPoints.clear();
      continue;
    }
    upperPoints.add(Offset(g.x(i), g.y(u)));
    lowerPoints.add(Offset(g.x(i), g.y(l)));
  }
  _drawBollingerFillSegment(canvas, upperPoints, lowerPoints);
}

void _drawBollingerFillSegment(
    Canvas canvas, List<Offset> upper, List<Offset> lower) {
  if (upper.length < 2 || lower.length != upper.length) return;
  final band = Path()..moveTo(upper.first.dx, upper.first.dy);
  for (final point in upper.skip(1)) {
    band.lineTo(point.dx, point.dy);
  }
  for (final point in lower.reversed) {
    band.lineTo(point.dx, point.dy);
  }
  band.close();
  canvas.drawPath(
      band, Paint()..color = const Color(0xff6574d9).withOpacity(.12));
}

void _paintBollingerPriceTags(Canvas canvas, Size size, _ChartLayout g,
    IndicatorResult study, int digits) {
  if (study.name != 'Bollinger Bands' || g.end <= g.start) return;
  final last = g.end - 1;
  final labels = <({String name, Color color, double value})>[];
  for (final series in study.series) {
    final label = switch (series.label.toLowerCase()) {
      'upper' => 'BB:Upper',
      'middle' => 'BB:Median',
      'lower' => 'BB:Lower',
      _ => '',
    };
    if (label.isEmpty) continue;
    final value = last < series.values.length ? series.values[last] : null;
    if (value == null || !value.isFinite) continue;
    final color = series.label.toLowerCase() == 'middle'
        ? const Color(0xffe64757)
        : const Color(0xff142dff);
    labels.add((name: label, color: color, value: value));
  }
  if (labels.isEmpty) return;

  final tagHeight = math.min(_u(20), g.plot.height).toDouble();
  final gap = _u(2);
  final tags = <({String text, Color color, double center})>[];
  for (final item in labels) {
    final y = g.y(item.value);
    if (y.isFinite) {
      tags.add((
        text: '${item.name} ${item.value.toStringAsFixed(digits)}',
        color: item.color,
        center: y
      ));
    }
  }
  tags.sort((a, b) => a.center.compareTo(b.center));
  for (var i = 1; i < tags.length; i++) {
    final previous = tags[i - 1];
    final current = tags[i];
    final minCenter = previous.center + tagHeight + gap;
    if (current.center < minCenter) {
      tags[i] = (text: current.text, color: current.color, center: minCenter);
    }
  }
  final maxCenter = g.plot.bottom - tagHeight / 2;
  if (tags.last.center > maxCenter) {
    final shift = tags.last.center - maxCenter;
    for (var i = 0; i < tags.length; i++) {
      final item = tags[i];
      tags[i] =
          (text: item.text, color: item.color, center: item.center - shift);
    }
  }

  final left = math.max(g.plot.left, size.width - _u(116)).toDouble();
  final rectWidth = size.width - left;
  for (final item in tags) {
    final center = item.center
        .clamp(g.plot.top + tagHeight / 2, g.plot.bottom - tagHeight / 2)
        .toDouble();
    final rect =
        Rect.fromLTWH(left, center - tagHeight / 2, rectWidth, tagHeight);
    canvas.drawRect(rect, Paint()..color = item.color);
    _axisText(canvas, item.text, rect, Colors.white);
  }
}

class _PositionPriceLinePainter extends CustomPainter {
  _PositionPriceLinePainter(this.color) : uiUnit = _u(1);

  final double uiUnit;

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset.zero,
      Offset(size.width, 0),
      Paint()
        ..color = color.withOpacity(.78)
        ..strokeWidth = _u(1.4),
    );
  }

  @override
  bool shouldRepaint(covariant _PositionPriceLinePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.uiUnit != uiUnit;
}

void _axisText(Canvas canvas, String value, Rect area, Color color) {
  final width = area.width - _u(8);
  if (width <= 0) return;
  final tp = TextPainter(
      text: TextSpan(text: value, style: _axisLabelStyle(color)),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.right,
      maxLines: 1,
      ellipsis: 'ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â¦ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¦')
    ..layout(minWidth: width, maxWidth: width);
  tp.paint(canvas, Offset(area.left + _u(4), area.center.dy - tp.height / 2));
  tp.dispose();
}

TextPainter _chartTextPainter(String value, Color color,
        {double size = 10, double? width}) =>
    TextPainter(
      text: TextSpan(
          text: value,
          style: FontUtil.GetStyle(
              color: color, fontSize: size, fontWeight: FontWeight.normal)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: 'ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â¦ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¦',
    )..layout(maxWidth: width ?? double.infinity);

void _text(Canvas canvas, String value, Offset offset, Color color,
    {double size = 10, double? width}) {
  if (width != null && width <= 0) return;
  final tp = _chartTextPainter(value, color, size: size, width: width);
  tp.paint(canvas, offset);
  tp.dispose();
}

void _paintTradingLevel(Canvas canvas, Rect plot, double priceY, double labelY,
    String label, Color color,
    {required bool pending}) {
  final linePaint = Paint()
    ..color = color.withOpacity(pending ? .76 : .9)
    ..strokeWidth = _u(1.2);
  if (pending) {
    _dash(canvas, Offset(plot.left, priceY), Offset(plot.right, priceY),
        linePaint);
  } else {
    canvas.drawLine(
        Offset(plot.left, priceY), Offset(plot.right, priceY), linePaint);
  }

  if (label.isEmpty) return;
  final availableWidth = math.max(0.0, plot.width - _u(16)).toDouble();
  if (availableWidth < _u(54)) return;
  final textPainter = TextPainter(
    text: TextSpan(
      text: label,
      style: FontUtil.GetStyle(
        color: Colors.white,
        fontSize: 9,
        fontWeight: FontWeight.w600,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: 'ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â¦ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¦',
  )..layout(maxWidth: availableWidth - _u(14));

  final tagWidth =
      math.min(availableWidth, textPainter.width + _u(14)).toDouble();
  final tagHeight = _u(18);
  final tagTop = (labelY - tagHeight / 2)
      .clamp(plot.top, math.max(plot.top, plot.bottom - tagHeight))
      .toDouble();
  final tagRect = Rect.fromLTWH(plot.left + _u(8), tagTop, tagWidth, tagHeight);
  canvas.drawRRect(
    RRect.fromRectAndRadius(tagRect, Radius.circular(SizeConfig.ui(4))),
    Paint()..color = color.withOpacity(.94),
  );
  textPainter.paint(
    canvas,
    Offset(tagRect.left + _u(7), tagRect.center.dy - textPainter.height / 2),
  );
  textPainter.dispose();
}

double? _tradeNumber(Object? value) {
  if (value == null) return null;
  final normalized = value.toString().trim().replaceAll(',', '');
  if (normalized.isEmpty || normalized == '--') return null;
  return double.tryParse(normalized.replaceAll(RegExp(r'[^0-9.+-]'), ''));
}

String _pendingOrderName(String type) => switch (type) {
      'BL' => 'LIMIT',
      'BS' => 'STOP',
      'SL' => 'LIMIT',
      'SS' => 'STOP',
      _ => 'ORDER',
    };

void _paintStatusLine(
    Canvas canvas, ChartBar bar, int digits, Color fg, Color valueColor,
    {required bool showOhlc,
    required bool showChange,
    required Offset offset,
    required double width}) {
  if (width <= 0) return;
  final spans = <TextSpan>[];
  if (showOhlc) {
    for (final pair in [
      ('O', bar.open),
      ('H', bar.high),
      ('L', bar.low),
      ('C', bar.close)
    ]) {
      if (spans.isNotEmpty) spans.add(const TextSpan(text: '  '));
      spans.add(TextSpan(text: '${pair.$1} ', style: TextStyle(color: fg)));
      spans.add(TextSpan(
          text: pair.$2.toStringAsFixed(digits),
          style: TextStyle(color: valueColor)));
    }
  }
  if (showChange && bar.open != 0) {
    final change = (bar.close / bar.open - 1) * 100;
    if (spans.isNotEmpty) spans.add(const TextSpan(text: '  '));
    spans.add(TextSpan(
        text: '${change > 0 ? '+' : ''}${change.toStringAsFixed(2)}%',
        style: TextStyle(color: valueColor)));
  }
  if (spans.isEmpty) return;
  TextPainter painter(double fontSize) => TextPainter(
      text: TextSpan(
          style: FontUtil.GetStyle(
                  color: fg, fontSize: fontSize, fontWeight: FontWeight.normal)
              .copyWith(fontFeatures: const [ui.FontFeature.tabularFigures()]),
          children: spans),
      textDirection: TextDirection.ltr,
      maxLines: 1)
    ..layout();
  var tp = painter(10);
  if (tp.width > width) {
    final fitted = math.max(8.0, 10 * width / tp.width);
    tp.dispose();
    tp = painter(fitted);
  }
  canvas.save();
  canvas.clipRect(Rect.fromLTWH(offset.dx, offset.dy, width, _u(13)));
  tp.paint(canvas, offset);
  canvas.restore();
  tp.dispose();
}

void _dash(Canvas canvas, Offset a, Offset b, Paint p) {
  if (!a.dx.isFinite || !a.dy.isFinite || !b.dx.isFinite || !b.dy.isFinite)
    return;
  final delta = b - a, len = delta.distance;
  if (len == 0) return;
  for (double d = 0; d < len; d += _u(7)) {
    canvas.drawLine(
        a + delta * (d / len), a + delta * (math.min(d + _u(4), len) / len), p);
  }
}

DateTime _chartDate(DateTime t, String zone) => zone == 'local'
    ? t.toLocal()
    : zone == 'Asia/Kolkata'
        ? t.toUtc().add(const Duration(hours: 5, minutes: 30))
        : t.toUtc();
String _twoDigits(int value) => value.toString().padLeft(2, '0');
String _date(DateTime t, String zone, bool daily) {
  final d = _chartDate(t, zone);
  final day = '${_twoDigits(d.day)}/${_twoDigits(d.month)}';
  final year = _twoDigits(d.year % 100);
  return daily
      ? '$day/$year'
      : '$day ${_twoDigits(d.hour)}:${_twoDigits(d.minute)}';
}

// TradingView-style compact labels: clock times within a session, dates at
// day boundaries, and month/year labels for longer resolutions. The priority
// controls which real bar times survive when the chart is zoomed out.
({String label, int priority}) _timeMark(
    DateTime d, DateTime? prior, ChartInterval interval) {
  final day = '${_twoDigits(d.day)}/${_twoDigits(d.month)}';
  final year = _twoDigits(d.year % 100);
  final yearChanged = prior != null && d.year != prior.year;
  final monthChanged = prior != null && (yearChanged || d.month != prior.month);
  final dayChanged = prior != null && (monthChanged || d.day != prior.day);
  if (interval.months >= 12) {
    return (
      label: '${d.year}',
      priority: d.year % 10 == 0
          ? 110
          : d.year % 5 == 0
              ? 100
              : 10
    );
  }
  if (interval.months > 0) {
    return (
      label: '${_twoDigits(d.month)}/$year',
      priority: yearChanged || d.month == 1
          ? 110
          : (d.month - 1) % 3 == 0
              ? 90
              : 10
    );
  }
  if (interval.minutes >= 1440) {
    return (
      label: yearChanged ? '$day/$year' : day,
      priority: yearChanged
          ? 120
          : monthChanged
              ? 110
              : d.day % 5 == 0
                  ? 60
                  : 10
    );
  }
  if (yearChanged) return (label: '$day/$year', priority: 120);
  if (dayChanged) return (label: day, priority: monthChanged ? 115 : 110);
  final minutes = d.hour * 60 + d.minute;
  var priority = 10;
  // Detect interval crossings as well as exact multiples. This handles
  // broker candle phases and session gaps without shifting a bar's time.
  const steps = [720, 360, 240, 180, 120, 60, 30, 15, 10, 5, 2];
  final before = prior == null ? minutes : prior.hour * 60 + prior.minute;
  for (var rank = 0; rank < steps.length; rank++) {
    final step = steps[rank];
    if (minutes % step == 0 ||
        (minutes > before && minutes ~/ step != before ~/ step)) {
      priority = 90 - rank * 7;
      break;
    }
  }
  return (
    label: '${_twoDigits(d.hour)}:${_twoDigits(d.minute)}',
    priority: priority
  );
}

TextStyle _timeLabelStyle(Color color) => FontUtil.GetStyle(
      color: color,
      fontSize: 10,
      fontWeight: FontWeight.normal,
    ).copyWith(fontFeatures: const [ui.FontFeature.tabularFigures()]);

double _timeLabelWidth(String label) {
  final painter = TextPainter(
      text: TextSpan(text: label, style: _timeLabelStyle(Colors.black)),
      textDirection: TextDirection.ltr,
      maxLines: 1)
    ..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

Rect _timeLabelRect(Rect plot, double axisHeight, double x, double width) {
  final w = math.min(plot.width, width);
  final left = (x - w / 2).clamp(plot.left, plot.right - w).toDouble();
  return Rect.fromLTWH(left, plot.bottom, w, axisHeight);
}

void _timeAxisText(Canvas canvas, String label, Rect area, Color color) {
  final width = area.width - _u(2);
  if (width <= 0) return;
  final painter = TextPainter(
      text: TextSpan(text: label, style: _timeLabelStyle(color)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: 'ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â¦ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¦',
      textAlign: TextAlign.center)
    ..layout(minWidth: width, maxWidth: width);
  canvas.save();
  canvas.clipRect(area);
  painter.paint(
      canvas, Offset(area.left + _u(1), area.center.dy - painter.height / 2));
  canvas.restore();
  painter.dispose();
}

enum _DrawingHit { none, area, stroke }

class _DrawingGeometry {
  _DrawingGeometry(this.a, this.b);
  final Offset a, b;
  final segments = <({Offset from, Offset to})>[];
  final labels = <({String text, Offset position, double size})>[];
  Rect? shape;
  Rect? levelArea;
  bool ellipse = false;

  static bool _finite(Offset p) => p.dx.isFinite && p.dy.isFinite;

  void _line(Offset from, Offset to) {
    if (_finite(from) && _finite(to)) segments.add((from: from, to: to));
  }

  void _label(String text, Offset position, {double size = 10}) {
    if (text.isNotEmpty && _finite(position)) {
      labels.add((text: text, position: position, size: size));
    }
  }

  static _DrawingGeometry? of(_ChartLayout g, ChartDrawing d) {
    final a = g.point(d.t1, d.p1), b = g.point(d.t2, d.p2);
    if (!_finite(a) || !_finite(b)) return null;
    final result = _DrawingGeometry(a, b);
    switch (d.kind) {
      case 'horizontal':
        result._line(Offset(g.plot.left, a.dy), Offset(g.plot.right, a.dy));
        break;
      case 'vertical':
        result._line(Offset(a.dx, g.plot.top), Offset(a.dx, g.plot.bottom));
        break;
      case 'ray':
        final delta = b - a;
        final end = delta.dx == 0
            ? Offset(a.dx, delta.dy > 0 ? g.plot.bottom : g.plot.top)
            : a +
                delta *
                    ((delta.dx > 0 ? g.plot.right - a.dx : g.plot.left - a.dx) /
                        delta.dx);
        result._line(a, end);
        break;
      case 'rectangle':
      case 'price':
      case 'date':
      case 'ellipse':
        result.shape = Rect.fromPoints(a, b);
        result.ellipse = d.kind == 'ellipse';
        if (d.kind == 'price') {
          result._label((d.p2 - d.p1).toStringAsFixed(g.c.digits), a);
        } else if (d.kind == 'date') {
          result._label(
              '${Duration(milliseconds: (d.t2 - d.t1).abs()).inHours}h', a);
        }
        break;
      case 'fib':
      case 'extension':
        final levels = d.kind == 'fib'
            ? const [0.0, .236, .382, .5, .618, .786, 1.0]
            : const [1.0, 1.272, 1.618, 2.0, 2.618];
        double? top, bottom;
        for (final f in levels) {
          final y = g.y(d.p1 + (d.p2 - d.p1) * f);
          if (!y.isFinite) continue;
          result._line(Offset(a.dx, y), Offset(b.dx, y));
          result._label('$f', Offset(math.min(a.dx, b.dx), y - g.u(12)));
          top = top == null ? y : math.min(top, y);
          bottom = bottom == null ? y : math.max(bottom, y);
        }
        if (top != null && bottom != null) {
          result.levelArea = Rect.fromLTRB(
              math.min(a.dx, b.dx), top, math.max(a.dx, b.dx), bottom);
        }
        break;
      case 'text':
        result._label(d.text, a, size: 12);
        // An empty annotation still needs a way to be selected/deleted.
        if (d.text.isEmpty) result._line(a, a);
        break;
      case 'buy':
      case 'sell':
        final sign = d.kind == 'buy' ? 1.0 : -1.0;
        result._line(a, Offset(a.dx, a.dy + sign * g.u(16)));
        result._line(a, Offset(a.dx - g.u(5), a.dy + sign * g.u(6)));
        result._line(a, Offset(a.dx + g.u(5), a.dy + sign * g.u(6)));
        break;
      default: // trend and brush (line segment)
        result._line(a, b);
    }
    return result;
  }

  // Clamp projection to the finite segment, including both endpoints.
  static bool _nearLine(Offset p, Offset a, Offset b, double tolerance) {
    final v = b - a;
    final lengthSquared = v.distanceSquared;
    if (lengthSquared == 0) return (p - a).distance <= tolerance;
    if (!lengthSquared.isFinite) return false;
    final delta = p - a;
    final t = ((delta.dx * v.dx + delta.dy * v.dy) / lengthSquared)
        .clamp(0.0, 1.0)
        .toDouble();
    return (p - (a + v * t)).distance <= tolerance;
  }

  static bool _inEllipse(Offset p, Rect bounds, double padding) {
    final rx = bounds.width / 2 + padding;
    final ry = bounds.height / 2 + padding;
    if (rx <= 0 || ry <= 0) return false;
    final dx = (p.dx - bounds.center.dx) / rx;
    final dy = (p.dy - bounds.center.dy) / ry;
    return dx * dx + dy * dy <= 1;
  }

  _DrawingHit hit(Offset p, double tolerance,
      {required bool selected, required double handleTolerance}) {
    // Keep both handles interactive while they are visible on the selection.
    if (selected &&
        ((p - a).distance <= handleTolerance ||
            (p - b).distance <= handleTolerance)) return _DrawingHit.stroke;
    for (final segment in segments) {
      if (_nearLine(p, segment.from, segment.to, tolerance)) {
        return _DrawingHit.stroke;
      }
    }
    for (final label in labels) {
      final tp = _chartTextPainter(label.text, Colors.black, size: label.size);
      final bounds = label.position & tp.size;
      tp.dispose();
      if (bounds.inflate(tolerance).contains(p)) return _DrawingHit.stroke;
    }
    final box = shape;
    if (box != null) {
      if (ellipse) {
        // Degenerate ellipses are selectable along their collapsed axis.
        if (box.width == 0 || box.height == 0) {
          if (_nearLine(p, a, b, tolerance)) return _DrawingHit.stroke;
        } else if (_inEllipse(p, box, tolerance)) {
          return _inEllipse(p, box, -tolerance)
              ? _DrawingHit.area
              : _DrawingHit.stroke;
        }
      } else if (box.inflate(tolerance).contains(p)) {
        // Thin / zero-size rectangles are covered by the expanded border.
        final inner = box.deflate(tolerance);
        return !inner.isEmpty && inner.contains(p)
            ? _DrawingHit.area
            : _DrawingHit.stroke;
      }
    }
    // Fib tools also accept taps between their rendered levels, but never
    // take precedence over another object's actual stroke or text.
    if (levelArea?.contains(p) == true) return _DrawingHit.area;
    return _DrawingHit.none;
  }

  void paint(Canvas canvas, Paint pen, Color color, double handleRadius,
      {required bool selected}) {
    final box = shape;
    if (box != null) {
      if (ellipse) {
        canvas.drawOval(box, pen);
      } else {
        canvas.drawRect(box, pen);
      }
    }
    // Keep labels interleaved with their Fibonacci levels, as before.
    for (var i = 0; i < segments.length; i++) {
      final segment = segments[i];
      canvas.drawLine(segment.from, segment.to, pen);
      if (levelArea != null && i < labels.length) {
        final label = labels[i];
        _text(canvas, label.text, label.position, color, size: label.size);
      }
    }
    if (levelArea == null) {
      for (final label in labels) {
        _text(canvas, label.text, label.position, color, size: label.size);
      }
    }
    if (selected) {
      final handle = Paint()..color = color;
      canvas.drawCircle(a, handleRadius, handle);
      canvas.drawCircle(b, handleRadius, handle);
    }
  }
}

class _TradingPainter extends CustomPainter {
  _TradingPainter(this.c, this.g, this.bg, this.fg,
      {this.crosshair, this.preview, this.selected});
  final NativeChartController c;
  final _ChartLayout g;
  final Color bg, fg;
  final Offset? crosshair;
  final ChartDrawing? preview;
  final int? selected;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);
    final plot = g.plot;
    if (!g.valid) return;
    final up = _hex(c.settings['candleUpColor'], Colors.green),
        down = _hex(c.settings['candleDownColor'], Colors.red),
        line = _seriesHex(c.settings['seriesColor'], Appcolor.greeen);
    final grid = Paint()
      ..color = (ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
          ? const Color(0xff30333d)
          : const Color(0xffe2e2e2))
      ..strokeWidth = _u(.65);
    // The bottom and right strips are dedicated scale interaction areas.
    // Determine badge positions before drawing the normal price marks, so a
    // live-price or crosshair badge cannot partially cover another price label.
    final showPriceAxis = c.settings['priceScale'] == true;
    final labelHeight = _axisLabelHeight();
    final live = c.replayEnd == null && c.type != 'columns'
        ? c.bid ?? (c.bars.isEmpty ? null : c.bars.last.close)
        : null;
    final liveColor =
        c.bars.isNotEmpty && c.bars.last.close < c.bars.last.open ? down : up;
    final liveY = live == null ? double.nan : g.y(live);
    final liveRect = showPriceAxis &&
            c.settings['lastPrice'] == true &&
            liveY.isFinite &&
            liveY >= plot.top &&
            liveY <= plot.bottom
        ? _axisBadgeRect(plot, size.width, liveY, labelHeight)
        : null;
    final cursorOnPlot = crosshair != null && plot.contains(crosshair!);
    final cursorRect = showPriceAxis && cursorOnPlot
        ? _axisBadgeRect(plot, size.width, crosshair!.dy, labelHeight)
        : null;
    // The crosshair is temporary and takes precedence if both badges collide.
    final showLiveBadge = liveRect != null &&
        (cursorRect == null || !liveRect.inflate(_u(1)).overlaps(cursorRect));
    canvas.drawLine(
        Offset(plot.left, plot.bottom), Offset(size.width, plot.bottom), grid);
    if (showPriceAxis)
      canvas.drawLine(
          Offset(plot.right, plot.top), Offset(plot.right, plot.bottom), grid);
    for (final mark in g.priceMarks(labelHeight)) {
      final y = mark.y;
      // Keep the real grid level even when a badge occupies its label area.
      if (c.settings['grid'] == true)
        canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), grid);
      if (!showPriceAxis) continue;
      final area = Rect.fromLTRB(
          plot.right, y - labelHeight / 2, size.width, y + labelHeight / 2);
      if (showLiveBadge && area.inflate(_u(1)).overlaps(liveRect!)) continue;
      if (cursorRect != null && area.inflate(_u(1)).overlaps(cursorRect))
        continue;
      _axisText(canvas, mark.label, area, fg);
    }
    final cursor = crosshair == null ? g.end - 1 : g.indexAt(crosshair!.dx);
    final cursorTime = cursorOnPlot
        ? _date(g.data[cursor].time, c.settings['timezone'] as String,
            c.interval.minutes >= 1440)
        : null;
    final timeCursorArea = cursorTime == null
        ? null
        : _timeLabelRect(
            plot,
            g.timeAxisHeight,
            g.x(cursor),
            _timeLabelWidth(cursorTime) + _u(10),
          );
    // Keep the vertical grid at the candle's actual x-coordinate. Hide only
    // the text that would collide with the temporary crosshair time badge.
    for (final mark in g.timeMarks()) {
      if (c.settings['grid'] == true)
        canvas.drawLine(
            Offset(mark.x, plot.top), Offset(mark.x, plot.bottom), grid);
      if (timeCursorArea != null &&
          mark.area.inflate(_u(2)).overlaps(timeCursorArea)) continue;
      _timeAxisText(canvas, mark.label, mark.area, fg);
    }
    final b = c.type == 'columns' && cursor < c.bars.length
        ? c.bars[cursor]
        : g.data[cursor];
    // The symbol and timeframe already appear above the chart. Preserve only
    // the original status values, with neutral O/H/L/C labels and candle colors.
    var headerY = _u(2);
    if (g.hasOhlc) {
      final valueColor = b.close >= b.open ? up : down;
      _paintStatusLine(canvas, b, c.digits, fg, valueColor,
          showOhlc: c.settings['ohlc'] == true,
          showChange: c.settings['barChange'] == true,
          offset: Offset(_u(4), headerY),
          width: math.max(0.0, size.width - _u(8)));
      headerY += _u(13);
    }
    if (g.hasCountdown) {
      final remain = b.time
          .add(Duration(minutes: c.interval.minutes))
          .difference(DateTime.now().toUtc())
          .inSeconds;
      if (remain >= 0)
        _text(
            canvas,
            'Next bar ${remain ~/ 60}:${(remain % 60).toString().padLeft(2, '0')}',
            Offset(_u(4), headerY),
            fg,
            size: 9);
      headerY += _u(12);
    }
    final bid = c.bid;
    final ask = c.ask;
    if (g.hasBidAsk && bid != null && ask != null) {
      _text(
        canvas,
        'Bid ${bid.toStringAsFixed(c.digits)}  Ask ${ask.toStringAsFixed(c.digits)}  Spread ${(ask - bid).toStringAsFixed(c.digits)}',
        Offset(_u(4), headerY),
        fg,
        size: 9,
        width: plot.width - _u(4),
      );
    }
    canvas.save();
    canvas.clipRect(plot);
    final type = c.type;
    final standardBarWidth = math.max(_u(1), math.min(g.slot * .68, _u(20)));
    // Candle bodies scale with the horizontal zoom slot, leaving a small gap
    // between bars. There is no fixed pixel cap, so pinch zoom enlarges candles.
    final candleBodyWidth = math.max(_u(.75), g.slot * .9);
    final width = const {'candles', 'hollow', 'heikin'}.contains(type)
        ? candleBodyWidth
        : standardBarWidth;
    final isLine =
        ['line', 'markers', 'step', 'area', 'hlc', 'baseline'].contains(type);
    if (isLine) {
      final path = Path();
      double? prev;
      for (var i = g.start; i < g.end; i++) {
        final x = g.x(i), y = g.y(g.data[i].close);
        if (!y.isFinite) continue;
        if (prev == null)
          path.moveTo(x, y);
        else {
          if (type == 'step') path.lineTo(x, prev);
          path.lineTo(x, y);
        }
        prev = y;
        if (type == 'markers')
          canvas.drawCircle(Offset(x, y), _u(2), Paint()..color = line);
      }
      if (['area', 'hlc', 'baseline'].contains(type) && prev != null) {
        final bottom =
            type == 'baseline' ? g.y(g.data[g.start].close) : plot.bottom;
        final fill = Path.from(path)
          ..lineTo(g.x(g.end - 1), bottom)
          ..lineTo(g.x(g.start), bottom)
          ..close();
        if (type == 'baseline') {
          canvas.save();
          canvas.clipRect(Rect.fromLTRB(plot.left, plot.top, plot.right,
              bottom.clamp(plot.top, plot.bottom).toDouble()));
          canvas.drawPath(fill, Paint()..color = up.withOpacity(.2));
          canvas.restore();
          canvas.save();
          canvas.clipRect(Rect.fromLTRB(
              plot.left,
              bottom.clamp(plot.top, plot.bottom).toDouble(),
              plot.right,
              plot.bottom));
          canvas.drawPath(fill, Paint()..color = down.withOpacity(.2));
          canvas.restore();
        } else {
          canvas.drawPath(
              fill,
              Paint()
                ..shader = LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      _seriesHex(c.settings['areaFillColor'], line)
                          .withOpacity(.28),
                      _seriesHex(c.settings['areaFillColor'], line)
                          .withOpacity(.02)
                    ]).createShader(plot));
        }
      }
      if (type == 'hlc') {
        for (final isHigh in [true, false]) {
          final p = Path();
          bool first = true;
          for (var i = g.start; i < g.end; i++) {
            final y = g.y(isHigh ? g.data[i].high : g.data[i].low);
            if (!y.isFinite) continue;
            if (first) {
              p.moveTo(g.x(i), y);
              first = false;
            } else {
              p.lineTo(g.x(i), y);
            }
          }
          canvas.drawPath(
            p,
            Paint()
              ..color = _seriesHex(
                  c.settings[isHigh ? 'hlcHighColor' : 'hlcLowColor'],
                  line.withOpacity(.45))
              ..style = PaintingStyle.stroke
              ..strokeWidth = _u(1),
          );
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = line
          ..style = PaintingStyle.stroke
          ..strokeWidth = _u(1.5),
      );
    } else {
      for (var i = g.start; i < g.end; i++) {
        final a = g.data[i],
            x = g.x(i),
            o = g.y(a.open),
            cl = g.y(a.close),
            h = g.y(a.high),
            l = g.y(a.low);
        if (![o, cl, h, l].every((v) => v.isFinite)) continue;
        final color = a.close >= a.open ? up : down;
        final pen = Paint()
          ..color = color
          ..strokeWidth = _u(1.1);
        final rect = Rect.fromLTRB(
          x - width / 2,
          math.min(o, cl),
          x + width / 2,
          math.max(o, cl) + _u(.8),
        );
        if (type == 'bars') {
          canvas.drawLine(Offset(x, h), Offset(x, l), pen);
          canvas.drawLine(Offset(x - width / 2, o), Offset(x, o), pen);
          canvas.drawLine(Offset(x, cl), Offset(x + width / 2, cl), pen);
        } else if (type == 'highlow') {
          canvas.drawRect(
              Rect.fromLTRB(
                  x - width / 3, math.min(h, l), x + width / 3, math.max(h, l)),
              pen);
        } else if (type == 'columns') {
          canvas.drawRect(rect, pen);
        } else if (type == 'point') {
          final ticks = math.max(
              1,
              math.min(500,
                  ((a.close - a.open).abs() / c.effectiveBrickSize).round()));
          for (var j = 0; j < ticks; j++) {
            final y = o + (cl - o) * (j + .5) / ticks;
            final r = math.min(_u(4), width * .45);
            if (a.close >= a.open) {
              canvas.drawLine(Offset(x - r, y - r), Offset(x + r, y + r), pen);
              canvas.drawLine(Offset(x + r, y - r), Offset(x - r, y + r), pen);
            } else {
              canvas.drawCircle(
                  Offset(x, y), r, pen..style = PaintingStyle.stroke);
            }
          }
        } else if (type == 'kagi') {
          if (i > g.start)
            canvas.drawLine(
              Offset(g.x(i - 1), o),
              Offset(x, o),
              pen..strokeWidth = _u(2),
            );
          canvas.drawLine(
            Offset(x, o),
            Offset(x, cl),
            pen..strokeWidth = _u(2),
          );
        } else {
          canvas.drawLine(Offset(x, h), Offset(x, l), pen);
          canvas.drawRect(
              rect,
              pen
                ..style = type == 'hollow' && a.close >= a.open
                    ? PaintingStyle.stroke
                    : PaintingStyle.fill);
        }
      }
    }
    var idx = 0;
    for (final study in c.studies.where((x) => x.overlay)) {
      _paintBollingerFill(canvas, g, study);
      for (final series in study.series) {
        final p = Paint()
          ..color = _studySeriesColor(study, series, idx++)
          ..style = PaintingStyle.stroke
          ..strokeWidth = _u(1.2);
        final path = Path();
        var started = false;
        for (var i = g.start; i < g.end && i < series.values.length; i++) {
          final v = series.values[i];
          if (v == null || !v.isFinite) {
            if (study.name != 'ZigZag') started = false;
            continue;
          }
          final y = g.y(v);
          if (!y.isFinite) continue;
          if (!started) {
            path.moveTo(g.x(i), y);
            started = true;
          } else {
            path.lineTo(g.x(i), y);
          }
        }
        canvas.drawPath(path, p);
      }
    }
    if (c.drawingsVisible && c.type != 'columns') {
      for (var i = 0; i < c.drawings.length; i++) {
        _paintDrawing(canvas, c.drawings[i], i == selected);
      }
      if (preview != null) _paintDrawing(canvas, preview!, true);
    }
    if (live != null && c.settings['priceLine'] == true) {
      final y = g.y(live);
      _dash(
        canvas,
        Offset(plot.left, y),
        Offset(plot.right, y),
        Paint()
          ..color = liveColor
          ..strokeWidth = _u(1),
      );
    }
    if (c.settings['bidAskLabels'] == true &&
        c.replayEnd == null &&
        c.type != 'columns' &&
        c.ask != null) {
      final y = g.y(c.ask!);
      _dash(
        canvas,
        Offset(plot.left, y),
        Offset(plot.right, y),
        Paint()
          ..color = down
          ..strokeWidth = _u(1),
      );
    }
    if (c.replayEnd == null && c.type != 'columns') {
      final tradeLevels =
          <({double y, String label, Color color, bool pending})>[];
      for (final order in c.orders) {
        if ('${order['S']}' != c.symbol) continue;
        final type = '${order['T']}'.toUpperCase();
        final isPosition = type == 'B' || type == 'S';
        final isPending = const ['BL', 'BS', 'SL', 'SS'].contains(type);
        if (!(isPosition && c.settings['showPositions'] == true ||
            isPending && c.settings['showOrders'] == true)) continue;

        final entry = _tradeNumber(order['P']);
        if (entry == null || entry <= 0) continue;
        final y = g.y(entry);
        if (!y.isFinite || y < plot.top || y > plot.bottom) continue;

        final isBuy = type.startsWith('B');
        final lineColor = isBuy ? up : down;
        final id = '${order['ID'] ?? ''}'.trim();
        // Market positions are rendered by the interactive Flutter overlay above.
        // Keep this painter for pending orders only, avoiding duplicate position
        // labels on top of the expandable position cards.
        if (isPending) {
          // The interactive Flutter overlay renders the order tag; this painter
          // only draws its dashed pending-price line.
          tradeLevels.add((y: y, label: '', color: lineColor, pending: true));
        }

        if (c.settings['showSLTP'] == true) {
          for (final item in [('SL', down), ('TP', up)]) {
            final value = _tradeNumber(order[item.$1]);
            if (value == null || value <= 0) continue;
            final levelY = g.y(value);
            if (levelY.isFinite &&
                levelY >= plot.top &&
                levelY <= plot.bottom) {
              tradeLevels.add((
                y: levelY,
                label:
                    '${item.$1}${id.isEmpty ? '' : ' #$id'} ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â¦ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· ${value.toStringAsFixed(c.digits)}',
                color: item.$2,
                pending: true,
              ));
            }
          }
        }
      }

      // Keep badges readable when several positions share or nearly share an entry.
      tradeLevels.sort((a, b) => a.y.compareTo(b.y));
      final labelCenters = <double>[];
      final badgeStep = _u(21);
      for (var i = 0; i < tradeLevels.length; i++) {
        final desired = tradeLevels[i].y;
        labelCenters.add(i == 0
            ? desired
            : math.max(desired, labelCenters[i - 1] + badgeStep).toDouble());
      }
      if (labelCenters.isNotEmpty) {
        final maxCenter = plot.bottom - _u(9);
        final overflow = labelCenters.last - maxCenter;
        if (overflow > 0) {
          for (var i = 0; i < labelCenters.length; i++) {
            labelCenters[i] -= overflow;
          }
        }
        for (var i = 0; i < tradeLevels.length; i++) {
          final level = tradeLevels[i];
          _paintTradingLevel(
              canvas, plot, level.y, labelCenters[i], level.label, level.color,
              pending: level.pending);
        }
      }
    }
    if (crosshair != null && plot.contains(crosshair!)) {
      final x = g.x(cursor);
      _dash(
        canvas,
        Offset(x, plot.top),
        Offset(x, plot.bottom),
        Paint()
          ..color = fg
          ..strokeWidth = _u(.8),
      );
      _dash(
        canvas,
        Offset(plot.left, crosshair!.dy),
        Offset(plot.right, crosshair!.dy),
        Paint()
          ..color = fg
          ..strokeWidth = _u(.8),
      );
    }
    canvas.restore();
    if (showLiveBadge && live != null) {
      canvas.drawRect(liveRect!, Paint()..color = liveColor);
      final value = c.settings['symbolLabels'] == true
          ? '${c.symbol} ${g.label(live)}'
          : g.label(live);
      _axisText(canvas, value, liveRect!, Colors.white);
    }
    for (final study in c.studies.where((x) => x.overlay)) {
      _paintBollingerPriceTags(canvas, size, g, study, c.digits);
    }
    if (c.settings['highLowLabels'] == true) {
      final visible = g.data.sublist(g.start, g.end);
      final hi = visible.map((b) => b.high).reduce(math.max),
          lo = visible.map((b) => b.low).reduce(math.min);
      _text(canvas, 'H ${hi.toStringAsFixed(c.digits)}',
          Offset(plot.left + _u(3), plot.top + _u(2)), fg);
      _text(canvas, 'L ${lo.toStringAsFixed(c.digits)}',
          Offset(plot.left + _u(3), plot.bottom - _u(14)), fg);
    }
    if (c.settings['studyLabels'] == true) {
      final studies = c.studies
          .where((x) => x.overlay)
          .map((s) => c.settings['studyValues'] == true
              ? '${s.name} ${s.series.first.values.length > cursor ? s.series.first.values[cursor]?.toStringAsFixed(c.digits) ?? '--' : '--'}'
              : s.name)
          .join(' ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¾Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€šÃ‚Â¦ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â· ');
      if (studies.isNotEmpty)
        _text(canvas, studies, Offset(_u(4), plot.top + _u(13)),
            _studyColors.first,
            width: plot.width - _u(8), size: 9);
    }
    if (cursorOnPlot) {
      if (cursorRect != null) {
        canvas.drawRect(cursorRect, Paint()..color = fg);
        _axisText(canvas, g.label(g.priceAt(crosshair!.dy)), cursorRect, bg);
      }
      if (timeCursorArea != null && cursorTime != null) {
        final badge = timeCursorArea.deflate(_u(2));
        if (badge.width > _u(2) && badge.height > _u(2)) {
          canvas.drawRect(badge, Paint()..color = fg);
          _timeAxisText(canvas, cursorTime, badge, bg);
        }
      }
    }
  }

  void _paintDrawing(Canvas canvas, ChartDrawing d, bool active) {
    final geometry = _DrawingGeometry.of(g, d);
    if (geometry == null) return;
    final color = active ? Colors.orange : _studyColors.first;
    final pen = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    geometry.paint(canvas, pen, color, g.u(3), selected: active);
  }

  @override
  bool shouldRepaint(covariant _TradingPainter oldDelegate) => true;
}

class _VolumePainter extends CustomPainter {
  _VolumePainter(this.c, this.fg, this.bg, this.g);
  final NativeChartController c;
  final Color fg, bg;
  final _ChartLayout g;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);
    canvas.drawLine(
      Offset(0, 0),
      Offset(size.width, 0),
      Paint()
        ..color = fg.withOpacity(.22)
        ..strokeWidth = _u(.7),
    );
    if (!g.valid || g.start >= g.end) return;

    final visible = g.data.sublist(g.start, g.end);
    final maxVolume = visible.map((bar) => bar.volume ?? 0.0).fold<double>(
        0.0, (maxValue, value) => value > maxValue ? value : maxValue);
    if (maxVolume <= 0) return;

    _text(canvas, 'Volume', Offset(g.plot.left, _u(3)), fg,
        width: math.max(0.0, g.plot.width - _u(4)), size: 9);
    final baseY = size.height - _u(3);
    final topY = size.height - _u(4) < _u(15) ? size.height - _u(4) : _u(15);
    final usableHeight = math.max(_u(1), baseY - topY);
    final barWidth = math.max(_u(1), math.min(g.slot * .68, _u(20)));
    for (var i = g.start; i < g.end; i++) {
      final bar = g.data[i];
      final volume = bar.volume;
      if (volume == null || volume <= 0) continue;
      final x = g.x(i);
      if (!x.isFinite ||
          x + barWidth < g.plot.left ||
          x - barWidth > g.plot.right) continue;
      final height = (volume / maxVolume * usableHeight)
          .clamp(_u(1), usableHeight)
          .toDouble();
      final color = bar.close >= bar.open
          ? _hex(c.settings['candleUpColor'], Colors.green)
          : _hex(c.settings['candleDownColor'], Colors.red);
      canvas.drawRect(
          Rect.fromLTRB(
              x - barWidth / 2, baseY - height, x + barWidth / 2, baseY),
          Paint()..color = color.withOpacity(.68));
    }
  }

  @override
  bool shouldRepaint(covariant _VolumePainter oldDelegate) => true;
}

class _IndicatorPainter extends CustomPainter {
  _IndicatorPainter(this.c, this.study, this.fg, this.bg, this.g);
  final NativeChartController c;
  final IndicatorResult study;
  final Color fg, bg;
  final _ChartLayout g;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);
    if (!g.valid) return;
    final values = <double>[...study.levels];
    for (final s in study.series) {
      for (var i = g.start; i < g.end && i < s.values.length; i++) {
        final v = s.values[i];
        if (v != null && v.isFinite) values.add(v);
      }
    }
    _text(
      canvas,
      study.name,
      Offset(_u(5), _u(3)),
      fg,
      width: size.width - _u(10),
    );
    if (values.isEmpty) {
      _text(canvas, 'Not enough history', Offset(_u(5), _u(24)), fg);
      return;
    }
    final min = values.reduce(math.min),
        max = values.reduce(math.max),
        range = math.max(max - min, 1e-10);
    final top = _u(19), bottom = math.max(_u(19), size.height - _u(4));
    double y(double p) => bottom - (p - min) / range * (bottom - top);
    canvas.drawLine(Offset(0, 0), Offset(size.width, 0),
        Paint()..color = fg.withOpacity(.25));
    for (final level in study.levels) {
      _dash(canvas, Offset(_u(4), y(level)), Offset(g.plot.right, y(level)),
          Paint()..color = fg.withOpacity(.3));
    }
    var color = 0;
    for (final s in study.series) {
      canvas.save();
      canvas.clipRect(
          Rect.fromLTRB(g.plot.left, top, g.plot.right, math.max(top, bottom)));
      final p = Paint()
        ..color = _studyColors[color++ % _studyColors.length]
        ..strokeWidth = 1.2
        ..style = PaintingStyle.stroke;
      final path = Path();
      var started = false;
      for (var i = g.start; i < g.end && i < s.values.length; i++) {
        final v = s.values[i];
        if (v == null || !v.isFinite) {
          started = false;
          continue;
        }
        final x = g.x(i);
        if (s.histogram) {
          canvas.drawLine(Offset(x, y(0).clamp(top, bottom).toDouble()),
              Offset(x, y(v)), p..strokeWidth = math.max(_u(1), g.slot * .6));
        } else if (!started) {
          path.moveTo(x, y(v));
          started = true;
        } else {
          path.lineTo(x, y(v));
        }
      }
      canvas.drawPath(path, p);
      canvas.restore();
      if (c.settings['studyValues'] == true &&
          g.end > 0 &&
          s.values.length >= g.end) {
        final last = s.values[g.end - 1];
        if (last != null)
          _text(canvas, last.toStringAsFixed(2),
              Offset(g.plot.right + _u(2), top + (color - 1) * _u(12)), p.color,
              width: math.max(_u(1), size.width - g.plot.right - _u(2)));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _IndicatorPainter oldDelegate) => true;
}

Future<void> showNativeChartSettings(
  BuildContext context,
  NativeChartController c, {
  void Function(String, Object)? onChanged,
  void Function(String, int)? onPeriodChanged,
  Color? accentColor,
}) async {
  await showModalBottomSheet<void>(
    isDismissible: true,
    enableDrag: true,
    context: context,
    isScrollControlled: true,
    backgroundColor: Appcolor.bgColor,
    shape: _sheetShape,
    builder: (sheetContext) {
      SizeConfig.bind(sheetContext);
      return SafeArea(
          child: FractionallySizedBox(
        heightFactor: .82,
        child: StatefulBuilder(builder: (context, refresh) {
          SizeConfig.bind(context);
          final sheetAccentColor = accentColor ?? Appcolor.greeen;
          void set(String key, Object value) {
            if (c.closed) return;
            c.setSetting(key, value);
            onChanged?.call(key, value);
            refresh(() {});
          }

          Widget section(String label) => Padding(
              padding: EdgeInsets.only(
                top: SizeConfig.ui(14),
                bottom: SizeConfig.ui(4),
              ),
              child: Text(label,
                  style: FontUtil.GetStyle(
                      fontSize: FontUtil.fontSize14,
                      color: sheetAccentColor,
                      fontWeight: FontWeight.w600)));
          Widget toggle(String key, String label) => SizedBox(
              height: SizeConfig.ui(38),
              child: Row(children: [
                Expanded(
                    child: Text(label,
                        style:
                            FontUtil.GetStyle(fontSize: FontUtil.fontSize14))),
                ProportionalControl(
                    width: 60,
                    height: 40,
                    child: Transform.scale(
                        scale: .75,
                        child: Switch.adaptive(
                          value: c.settings[key] == true,
                          activeColor: sheetAccentColor,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onChanged: (value) => set(key, value),
                        ))),
              ]));
          Widget choice(String key, String label, Map<String, String> values,
              {bool swatch = false}) {
            final current = values.containsKey(c.settings[key])
                ? c.settings[key] as String
                : values.keys.first;
            Widget valueLabel(String value) =>
                Row(mainAxisSize: MainAxisSize.min, children: [
                  if (swatch && value.startsWith('#'))
                    Container(
                        width: SizeConfig.ui(15),
                        height: SizeConfig.ui(15),
                        margin: EdgeInsets.only(right: SizeConfig.ui(8)),
                        decoration: BoxDecoration(
                            color: _hex(value, Appcolor.bgColor),
                            borderRadius:
                                BorderRadius.circular(SizeConfig.ui(3)),
                            border: Border.all(
                                width: SizeConfig.ui(1),
                                color: Appcolor.bordercolor))),
                  Flexible(
                      child: Text(values[value] ?? value,
                          overflow: TextOverflow.ellipsis,
                          style: FontUtil.GetStyle(
                              fontSize: FontUtil.fontSize14))),
                ]);
            return Padding(
                padding: EdgeInsets.symmetric(vertical: SizeConfig.ui(6)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(label,
                        style: FontUtil.GetStyle(
                            fontSize: FontUtil.fontSize12,
                            color: Appcolor.grey2)),
                    SizedBox(height: SizeConfig.ui(6)),
                    PopupMenuButton<String>(
                      tooltip: '',
                      position: PopupMenuPosition.under,
                      color: Appcolor.surfaceColor,
                      surfaceTintColor: Colors.transparent,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(SizeConfig.ui(8)),
                          side: BorderSide(
                              width: SizeConfig.ui(1),
                              color: Appcolor.grey4.withOpacity(.25))),
                      onSelected: (value) => set(key, value),
                      itemBuilder: (displayMetricsContext) {
                        SizeConfig.bind(displayMetricsContext);
                        return [
                          for (final value in values.keys)
                            PopupMenuItem<String>(
                              height: SizeConfig.ui(48),
                              value: value,
                              child: valueLabel(value),
                              padding: EdgeInsets.symmetric(
                                horizontal: appSheetHorizontalPadding,
                              ),
                            )
                        ];
                      },
                      child: Container(
                        height: SizeConfig.ui(40),
                        padding: EdgeInsets.symmetric(
                          horizontal: SizeConfig.ui(12),
                        ),
                        decoration: BoxDecoration(
                            color: Appcolor.surfaceColor,
                            borderRadius: BorderRadius.circular(
                              SizeConfig.ui(8),
                            ),
                            border: Border.all(
                                width: SizeConfig.ui(1),
                                color: Appcolor.bordercolor)),
                        child: Row(
                          children: [
                            Expanded(child: valueLabel(current)),
                            Icon(Icons.keyboard_arrow_down_rounded,
                                size: SizeConfig.ui(20), color: Appcolor.grey2)
                          ],
                        ),
                      ),
                      padding: EdgeInsets.all(SizeConfig.ui(8)),
                    ),
                  ],
                ));
          }

          Widget number(
                  String label, double value, Future<void> Function() action) =>
              InkWell(
                  onTap: action,
                  child: Container(
                      height: SizeConfig.ui(42),
                      alignment: Alignment.center,
                      child: Row(children: [
                        Expanded(
                            child: Text(label,
                                style: FontUtil.GetStyle(
                                    fontSize: FontUtil.fontSize14))),
                        Text(
                            value == value.roundToDouble()
                                ? value.toInt().toString()
                                : value.toString(),
                            style: FontUtil.GetStyle(
                                fontSize: FontUtil.fontSize14,
                                color: Appcolor.grey2)),
                        SizedBox(width: SizeConfig.ui(6)),
                        Icon(Icons.chevron_right,
                            size: SizeConfig.ui(18), color: Appcolor.grey2)
                      ])));
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sheetHeading(Language.t('chartSettings', 'Chart settings')),
                Expanded(
                    child: ListView(
                        padding: EdgeInsets.fromLTRB(
                          appSheetHorizontalPadding,
                          0,
                          appSheetHorizontalPadding,
                          SizeConfig.ui(20),
                        ),
                        children: [
                      section(Language.t('style', 'Style')),
                      choice('chartType', Language.t('chartType', 'Chart type'),
                          chartTypes),
                      toggle(
                          'priceLine', Language.t('priceLine', 'Price line')),
                      for (final control in chartColorControls(c.type,
                          darkMode: Appcolor.darkModeEnabled.value))
                        choice(
                            control.setting,
                            Language.t(control.labelKey, control.label),
                            control.colors,
                            swatch: true),
                      toggle('grid', 'Grid'),
                      section(Language.t('statusLine', 'Status line')),
                      for (final entry in {
                        'ohlc': Language.t('showOhlc', 'OHLC values'),
                        'barChange': Language.t('barChange', 'Bar change'),
                        'studyLabels': 'Indicator titles',
                        'studyValues': 'Indicator values',
                        'countdown': 'Candle countdown'
                      }.entries)
                        toggle(entry.key, entry.value),
                      if (['renko', 'point', 'kagi', 'break'].contains(c.type))
                        section('Chart parameters'),
                      if (['renko', 'point', 'kagi'].contains(c.type))
                        number('Brick / reversal size (0 = auto)',
                            (c.settings['brickSize'] as num).toDouble(),
                            () async {
                          final v = await _numberDialog(context, 'Price size',
                              (c.settings['brickSize'] as num).toDouble(),
                              min: 0);
                          if (context.mounted && v != null) set('brickSize', v);
                        }),
                      if (c.type == 'point')
                        number('Reversal boxes',
                            (c.settings['reversal'] as num).toDouble(),
                            () async {
                          final v = await _numberDialog(
                              context,
                              'Reversal boxes',
                              (c.settings['reversal'] as num).toDouble(),
                              min: 1,
                              max: 10);
                          if (context.mounted && v != null)
                            set('reversal', v.round());
                        }),
                      if (c.type == 'break')
                        number('Line break count',
                            (c.settings['lineBreak'] as num).toDouble(),
                            () async {
                          final v = await _numberDialog(context, 'Line count',
                              (c.settings['lineBreak'] as num).toDouble(),
                              min: 1, max: 10);
                          if (context.mounted && v != null)
                            set('lineBreak', v.round());
                        }),
                      if (c.indicators.isNotEmpty) section('Indicator periods'),
                      for (final name in c.indicators)
                        number(
                            name,
                            (c.periods[name] ?? indicatorDefaultPeriod(name))
                                .toDouble(), () async {
                          final v = await _numberDialog(
                              context,
                              name,
                              (c.periods[name] ?? indicatorDefaultPeriod(name))
                                  .toDouble(),
                              min: 2,
                              max: 200);
                          if (context.mounted && v != null && !c.closed) {
                            c.setPeriod(name, v.round());
                            onPeriodChanged?.call(name, v.round());
                            refresh(() {});
                          }
                        }),
                      SizedBox(height: SizeConfig.ui(18)),
                      // SizedBox(
                      //     height: SizeConfig.ui(42),
                      //     child: _optionTile(
                      //         Language.t(
                      //             'resetSettings', 'Reset chart settings'),
                      //         false, () {
                      //       if (c.closed) return;
                      //       c.resetSettings();
                      //       for (final entry in chartDefaults.entries) {
                      //         onChanged?.call(entry.key, entry.value);
                      //       }
                      //       refresh(() {});
                      //     })),
                    ])),
              ]);
        }),
      ));
    },
  );
}

Future<double?> _numberDialog(
    BuildContext context, String title, double initial,
    {required double min, double max = double.infinity}) async {
  var value = initial.toString();
  return showDialog<double>(
    context: context,
    builder: (ctx) {
      SizeConfig.bind(ctx);
      return AlertDialog(
        title: Text(title),
        content: TextFormField(
            initialValue: value,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (v) => value = v),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
              onPressed: () {
                final v = double.tryParse(value);
                if (v != null && v.isFinite && v >= min && v <= max)
                  Navigator.pop(ctx, v);
              },
              child: const Text('Apply'))
        ],
        titlePadding: EdgeInsets.fromLTRB(
          appSheetHorizontalPadding,
          SizeConfig.ui(24),
          appSheetHorizontalPadding,
          0,
        ),
        contentPadding: EdgeInsets.fromLTRB(
          appSheetHorizontalPadding,
          SizeConfig.ui(16),
          appSheetHorizontalPadding,
          SizeConfig.ui(24),
        ),
        actionsPadding: EdgeInsets.fromLTRB(
          appSheetHorizontalPadding,
          0,
          appSheetHorizontalPadding,
          SizeConfig.ui(24),
        ),
        buttonPadding: EdgeInsets.symmetric(horizontal: SizeConfig.ui(8)),
      );
    },
  );
}

class _ReleaseClarityMask extends StatelessWidget {
  final Widget child;
  const _ReleaseClarityMask({required this.child});

  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    return child;
  }
}
