import 'package:reusable_trading_chart/styles/Colors.dart';
import 'package:reusable_trading_chart/styles/FontStyle.dart';
import 'package:reusable_trading_chart/styles/language.dart';
import 'package:reusable_trading_chart/charts/chart_indicators.dart'
    show indicatorNames;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:reusable_trading_chart/styles/size.dart';
import 'package:reusable_trading_chart/styles/layout.dart';

/// Shared indicator selection and picker used by all chart screens.
enum ChartIndicatorScope {
  newOrder,
  multipleCharts,
  chartPage,
  symbolDetail,
  standalone
}

extension ChartIndicatorScopeLayout on ChartIndicatorScope {
  bool get isFullChart =>
      this == ChartIndicatorScope.chartPage ||
      this == ChartIndicatorScope.symbolDetail;
}

class ChartIndicatorSelection {
  ChartIndicatorSelection._();

  static const String _multipleChartsPreferencesKey =
      'multiple_chart_indicators';
  static const String _newOrderPreferencesKey = 'new_order_chart_indicators';
  // Keep the picker aligned with indicators the chart engine can calculate.
  static final List<String> indicators = List<String>.unmodifiable(
    indicatorNames.where((name) => name != 'Volume'),
  );

  static final Map<ChartIndicatorScope, Set<String>> _selections = {};
  static final Set<ChartIndicatorScope> _loadedScopes = {};
  static final Map<ChartIndicatorScope, Future<void>> _loadFutures = {};
  static final Map<ChartIndicatorScope, Future<void>> _saveQueues = {};

  /// Notifies the main Chart page only when its own selection changes.
  static final ValueNotifier<List<String>> chartPageSelection =
      ValueNotifier<List<String>>(const <String>[]);

  static List<String> selected({
    required ChartIndicatorScope scope,
  }) =>
      indicators
          .where((_selections[scope] ?? <String>{}).contains)
          .toList(growable: false);

  static Future<void> load({required ChartIndicatorScope scope}) async {
    if (_loadedScopes.contains(scope)) return;
    final pending = _loadFutures[scope];
    if (pending != null) return pending;
    final future = _loadFromPreferences(scope);
    _loadFutures[scope] = future;
    try {
      await future;
    } finally {
      _loadFutures.remove(scope);
    }
  }

  static Future<void> _loadFromPreferences(
    ChartIndicatorScope scope,
  ) async {
    final preferences = Language.prefs ?? await SharedPreferences.getInstance();
    Language.prefs ??= preferences;
    if (_loadedScopes.contains(scope)) return;
    final key = switch (scope) {
      ChartIndicatorScope.newOrder => _newOrderPreferencesKey,
      ChartIndicatorScope.multipleCharts => _multipleChartsPreferencesKey,
      ChartIndicatorScope.chartPage => 'chart_page_indicators',
      ChartIndicatorScope.symbolDetail => 'symbol_detail_chart_indicators',
      ChartIndicatorScope.standalone => 'reusable_chart_indicators',
    };
    // Each chart context keeps its own local selection. The main Chart page
    // uses the same `chartPage` scope regardless of how that page was opened.
    final stored = preferences.getStringList(key) ?? <String>[];
    _selections[scope] = stored.where(indicators.contains).toSet();
    _loadedScopes.add(scope);
    if (scope == ChartIndicatorScope.chartPage) {
      chartPageSelection.value = selected(scope: scope);
    }
  }

  static Future<void> _save(
    Set<String> selection,
    ChartIndicatorScope scope,
  ) {
    _selections[scope] = selection.where(indicators.contains).toSet();
    _loadedScopes.add(scope);
    if (scope == ChartIndicatorScope.chartPage) {
      chartPageSelection.value = selected(scope: scope);
    }
    final ordered = selected(scope: scope);
    final key = switch (scope) {
      ChartIndicatorScope.newOrder => _newOrderPreferencesKey,
      ChartIndicatorScope.multipleCharts => _multipleChartsPreferencesKey,
      ChartIndicatorScope.chartPage => 'chart_page_indicators',
      ChartIndicatorScope.symbolDetail => 'symbol_detail_chart_indicators',
      ChartIndicatorScope.standalone => 'reusable_chart_indicators',
    };
    final previous = _saveQueues[scope] ?? Future<void>.value();
    final next = previous.catchError((_) {}).then((_) async {
      final preferences =
          Language.prefs ?? await SharedPreferences.getInstance();
      Language.prefs ??= preferences;
      await preferences.setStringList(key, ordered);
    }).catchError((_) {});
    _saveQueues[scope] = next;
    return next;
  }

  static Future<void> saveSelection(
    Iterable<String> selection, {
    required ChartIndicatorScope scope,
  }) =>
      _save(selection.toSet(), scope);

  static Future<void> showSheet(
    BuildContext context, {
    required ChartIndicatorScope scope,
    ValueChanged<List<String>>? onChanged,
  }) async {
    await load(scope: scope);
    final selectedIndicators = Set<String>.of(_selections[scope] ?? <String>{});
    var selectionChanged = false;
    await showModalBottomSheet<void>(
      isDismissible: true,
      enableDrag: true,
      context: context,
      isScrollControlled: true,
      backgroundColor: Appcolor.surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(SizeConfig.ui(20))),
      ),
      builder: (sheetContext) {
        SizeConfig.bind(sheetContext);
        return StatefulBuilder(
          builder: (context, setSheetState) {
            SizeConfig.bind(context);
            return SafeArea(
              child: DraggableScrollableSheet(
                expand: false,
                initialChildSize: 0.85,
                minChildSize: 0.45,
                maxChildSize: 0.95,
                shouldCloseOnMinExtent: true,
                builder: (context, scrollController) {
                  SizeConfig.bind(context);
                  return Padding(
                    padding: EdgeInsets.fromLTRB(
                      appSheetHorizontalPadding,
                      SizeConfig.ui(10),
                      appSheetHorizontalPadding,
                      SizeConfig.ui(20),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.max,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: SizeConfig.ui(40),
                            height: SizeConfig.ui(4),
                            decoration: BoxDecoration(
                              color: Appcolor.grey4.withOpacity(0.35),
                              borderRadius: BorderRadius.circular(
                                SizeConfig.ui(4),
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: SizeConfig.ui(24)),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                Language.t('indicators', 'Indicators'),
                                style: FontUtil.GetStyle(
                                  fontSize: FontUtil.fontSize18,
                                  color: Appcolor.grey1,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                foregroundColor: Appcolor.greeen,
                                disabledForegroundColor: Appcolor.grey4,
                              ),
                              onPressed: selectedIndicators.isEmpty
                                  ? null
                                  : () {
                                      setSheetState(() {
                                        selectedIndicators.clear();
                                        selectionChanged = true;
                                      });
                                    },
                              child: Text(Language.t(
                                'clearAll',
                                'Clear all',
                              )),
                            ),
                            const AppSheetCloseButton(),
                          ],
                        ),
                        SizedBox(height: SizeConfig.ui(18)),
                        Expanded(
                          child: GridView.builder(
                            controller: scrollController,
                            itemCount: indicators.length,
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: SizeConfig.ui(10),
                              crossAxisSpacing: SizeConfig.ui(10),
                              mainAxisExtent: SizeConfig.ui(38),
                            ),
                            itemBuilder: (context, index) {
                              SizeConfig.bind(context);

                              final indicator = indicators[index];
                              final isSelected =
                                  selectedIndicators.contains(indicator);
                              return InkWell(
                                borderRadius: BorderRadius.circular(
                                  SizeConfig.ui(8),
                                ),
                                onTap: () {
                                  setSheetState(() {
                                    if (isSelected) {
                                      selectedIndicators.remove(indicator);
                                    } else {
                                      selectedIndicators.add(indicator);
                                    }
                                    selectionChanged = true;
                                  });
                                },
                                child: Container(
                                  alignment: Alignment.center,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: SizeConfig.ui(8),
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? Appcolor.greeen.withOpacity(0.1)
                                        : Appcolor.surfaceColor,
                                    border: Border.all(
                                      width: SizeConfig.ui(1),
                                      color: isSelected
                                          ? Appcolor.greeen
                                          : Appcolor.grey4.withOpacity(0.2),
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      SizeConfig.ui(8),
                                    ),
                                  ),
                                  child: Text(
                                    indicator,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: FontUtil.GetStyle(
                                      fontSize: FontUtil.fontSize14,
                                      color: isSelected
                                          ? (Appcolor.darkModeEnabled.value
                                              ? Colors.white
                                              : Appcolor.greeen)
                                          : Appcolor.grey1,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
    if (selectionChanged) {
      final selection = Set<String>.of(selectedIndicators);
      // Persist and rebuild once after the user finishes selecting. This
      // avoids recalculating every active indicator on every checkbox tap.
      await _save(selection, scope);
      onChanged?.call(
        indicators.where(selection.contains).toList(growable: false),
      );
    }
  }
}
