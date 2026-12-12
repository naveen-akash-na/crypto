import 'dart:async';
import 'dart:convert';
import 'dart:collection';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:reusable_trading_chart/charts/chart_host.dart';
import 'package:reusable_trading_chart/styles/subscribe.dart';
import 'package:reusable_trading_chart/styles/language.dart';
import 'chart_options.dart';
import 'chart_indicators.dart';
import 'chart_models.dart';
export 'chart_models.dart';

class _Request {
  _Request(this.kind, this.generation, this.end);
  final String kind;
  final int generation, end;
}

/// One preference record per screen, never per active chart elsewhere.
/// Language.load() initializes preferences before any chart screen is mounted.
class ChartSettingsStore {
  static ({
    Map<String, Object> settings,
    String interval,
    Map<String, int> periods
  }) read(String scope,
      {Map<String, Object> defaults = chartDefaults,
      String timeframe = '15m'}) {
    final settings = Map<String, Object>.of(defaults);
    final periods = <String, int>{};
    var interval = ChartInterval.of(timeframe).label;
    try {
      final saved =
          jsonDecode(Language.prefs?.getString('native_chart_$scope') ?? '{}');
      if (saved is Map) {
        final values = saved['settings'];
        if (values is Map) {
          for (final entry in defaults.entries) {
            final value = values[entry.key];
            if (value != null &&
                value.runtimeType == entry.value.runtimeType &&
                (entry.key != 'chartType' || chartTypes.containsKey(value))) {
              settings[entry.key] = value;
            }
          }
        }
        final storedPeriods = saved['periods'];
        if (storedPeriods is Map) {
          for (final entry in storedPeriods.entries) {
            if (entry.key is String && entry.value is int) {
              periods[entry.key as String] =
                  (entry.value as int).clamp(2, 200).toInt();
            }
          }
        }
        final tf = saved['interval'];
        if (tf is String && ChartInterval.all.any((item) => item.label == tf))
          interval = tf;
      }
    } catch (_) {
      // Invalid or older saved values fall back to this screen's defaults.
    }
    return (settings: settings, interval: interval, periods: periods);
  }

  static Future<void> write(String scope, Map<String, Object> settings,
      String interval, Map<String, int> periods) async {
    // Capture a snapshot before any asynchronous work or route disposal.
    final value = jsonEncode(
        {'settings': settings, 'interval': interval, 'periods': periods});
    final prefs = Language.prefs ?? await SharedPreferences.getInstance();
    await prefs.setString('native_chart_$scope', value);
  }
}

/// Shared native chart controller. Each instance has independent history and view
/// state; the HomePage owns the only socket and broadcasts real ticks to it.
class NativeChartController extends ChangeNotifier
    implements ChartPayloadSubscriber, ChartTradingDataSubscriber {
  NativeChartController(this.callback,
      {required this.scope,
      String? settingsScope,
      String timeframe = '15m',
      this.returnsEnabled = false,
      this.restoreSettings = true,
      this.externalDataMode = false})
      : settingsScope = settingsScope ?? scope,
        interval = ChartInterval.of(timeframe) {
    if (restoreSettings) {
      final saved =
          ChartSettingsStore.read(this.settingsScope, timeframe: timeframe);
      settings.addAll(saved.settings);
      periods.addAll(saved.periods);
      interval = ChartInterval.of(saved.interval);
    }
  }
  final ChartHost callback;
  final String scope, settingsScope;
  final bool returnsEnabled, restoreSettings, externalDataMode;
  ChartInterval interval;
  String symbol = '';
  int digits = 5;
  final Map<String, Object> settings = Map.of(chartDefaults);
  List<String> indicators = [];
  final Map<String, int> periods = {};
  List<ChartBar> bars = [], displayBars = [], _daily = [], _sourceBars = [];
  List<IndicatorResult> studies = [];
  final SplayTreeMap<int, ChartBar> _baseBars = SplayTreeMap<int, ChartBar>();
  final List<(DateTime, double)> _waitingTicks = [];
  List<Map<String, dynamic>> orders = [];
  double? bid, ask;
  DateTime? _lastTick;
  int? _historyStart;
  int? _rangeEnd;
  int _generation = 0;
  bool _started = false,
      _disposed = false,
      loading = false,
      loadingOlder = false,
      noMore = false;
  String? error;
  static int _sequence = 0;
  static final Expando<Map<String, List<ChartBar>>> _accountCaches = Expando();
  Map<String, List<ChartBar>> get _cache =>
      _accountCaches[callback] ??= <String, List<ChartBar>>{};
  final Map<String, _Request> _pending = {};
  Timer? _repaint;
  // A chart can remain mounted underneath the full Chart page (for example,
  // the chart embedded in New Order). Keep ingesting its quotes while covered,
  // but defer the expensive transforms/indicator calculations until visible.
  bool _liveUpdatesPaused = false;
  bool _pausedChanges = false;
  double zoom = 1, pan = 0, priceZoom = 1, priceOffset = 0;
  // Absolute market-price endpoints. Once the right scale is dragged, this
  // range remains fixed across live quotes, history loading and time zoom.
  ({double min, double max})? manualPriceRange;
  void setManualPriceRange(double min, double max, {bool notify = true}) {
    if (_disposed || !min.isFinite || !max.isFinite || max <= min) return;
    if (type != 'columns' && settings['scale'] == 'log' && min <= 0) return;
    manualPriceRange = (min: min, max: max);
    priceZoom = 1;
    priceOffset = 0;
    if (notify) notifyListeners();
  }

  void resetPriceScale({bool notify = true}) {
    manualPriceRange = null;
    priceZoom = 1;
    priceOffset = 0;
    if (notify && !_disposed) notifyListeners();
  }

  int? replayEnd;
  bool drawingsVisible = true, drawingsLocked = false;
  String? drawingTool;
  List<ChartDrawing> drawings = [];
  final List<List<ChartDrawing>> _undo = [], _redo = [];
  String get type => settings['chartType'] as String;
  double get effectiveBrickSize =>
      chartBrickSize(bars, (settings['brickSize'] as num).toDouble(), digits);
  ({double? high, double? low}) priceRange(Duration window) {
    if (_baseBars.isEmpty || window <= Duration.zero) {
      return (high: null, low: null);
    }

    // Use source candles rather than the transformed/display series. Display
    // bars may be grouped (or synthetic, for example Renko) and are not a
    // reliable source for market price extremes.
    final sourceBars = _sourceBars;
    if (sourceBars.isEmpty) return (high: null, low: null);
    final end = _lastTick ?? sourceBars.last.time;
    final cutoff = end.subtract(window);
    final sourceInterval = ChartInterval.base(interval.source);
    // Monthly/yearly source candles cannot provide a meaningful rolling
    // 24-hour high/low. Let the caller use the broker's 24-hour snapshot.
    if (sourceInterval.minutes > const Duration(hours: 24).inMinutes) {
      return (high: null, low: null);
    }
    final candleDuration = Duration(minutes: sourceInterval.minutes);
    double? high;
    double? low;

    // Locate the first candle that overlaps the requested window. The source
    // series is chronological, so a 24-hour summary should not rescan months
    // of history on each live quote.
    var lowIndex = 0;
    var highIndex = sourceBars.length;
    while (lowIndex < highIndex) {
      final middle = lowIndex + ((highIndex - lowIndex) >> 1);
      if (sourceBars[middle].time.add(candleDuration).isBefore(cutoff)) {
        lowIndex = middle + 1;
      } else {
        highIndex = middle;
      }
    }

    for (var i = lowIndex; i < sourceBars.length; i++) {
      final bar = sourceBars[i];
      if (bar.time.isAfter(end) ||
          !bar.high.isFinite ||
          !bar.low.isFinite ||
          bar.high <= 0 ||
          bar.low <= 0 ||
          bar.high < bar.low) continue;
      high = high == null ? bar.high : math.max(high, bar.high).toDouble();
      low = low == null ? bar.low : math.min(low, bar.low).toDouble();
    }

    // Include the latest streamed quote even if history has not yet created
    // the active candle for its timestamp.
    final current = bid;
    if (current != null && current.isFinite && current > 0) {
      high = high == null ? current : math.max(high, current).toDouble();
      low = low == null ? current : math.min(low, current).toDouble();
    }
    return (high: high, low: low);
  }

  String get _cacheKey => '$symbol/${interval.source}';
  String get _drawingKey =>
      'native_drawings_${scope}_${Uri.encodeComponent(symbol)}';
  bool get closed => _disposed;
  bool _notificationScheduled = false;

  // Registration can synchronously broadcast trading data to other charts
  // while a route is mounting. Do not mark their AnimatedBuilders dirty
  // during Flutter's build/layout/paint phase. Update the model immediately,
  // but coalesce listener notifications until the end of that frame.
  @override
  void notifyListeners() {
    if (_disposed) return;
    if (_liveUpdatesPaused) {
      _pausedChanges = true;
      return;
    }
    if (_notificationScheduled) return;
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      _notificationScheduled = true;
      scheduler.addPostFrameCallback((_) {
        _notificationScheduled = false;
        if (_disposed) return;
        if (_liveUpdatesPaused) {
          _pausedChanges = true;
          return;
        }
        super.notifyListeners();
      });
      return;
    }
    super.notifyListeners();
  }

  /// Defers expensive chart rendering while this chart is obscured by another
  /// route. Quotes/history continue updating the model and are rendered once
  /// when [resumeLiveUpdates] is called.
  void pauseLiveUpdates() {
    if (_disposed || _liveUpdatesPaused) return;
    _liveUpdatesPaused = true;
    _repaint?.cancel();
    _repaint = null;
  }

  void resumeLiveUpdates() {
    if (_disposed || !_liveUpdatesPaused) return;
    _liveUpdatesPaused = false;
    if (!_pausedChanges) return;
    _pausedChanges = false;
    _rebuild();
    notifyListeners();
  }

  bool hasRequest(String id) => _pending.containsKey(id);
  void start(String name, int precision) {
    if (_disposed) return;
    final shouldRegister = !_started;
    if (shouldRegister) _started = true;
    setSymbol(name, precision);
    if (shouldRegister) callback.registerNativeChart(this);
  }

  Future<void> savePreferences() async {
    if (_disposed || !restoreSettings) return;
    await ChartSettingsStore.write(settingsScope,
        {...chartDefaults, ...settings}, interval.label, periods);
  }

  void setSymbol(String name, int precision) {
    if (_disposed || name.isEmpty || name == symbol && digits == precision)
      return;
    _cancelRequests();
    _generation++;
    symbol = name;
    digits = precision.clamp(0, 10).toInt();
    _daily = [];
    bid = null;
    ask = null;
    _lastTick = null;
    drawings = [];
    _undo.clear();
    _redo.clear();
    unawaited(_loadDrawings());
    _reload();
    if (returnsEnabled)
      _request('returns', 'D', DateTime.now().millisecondsSinceEpoch ~/ 1000,
          370 * 86400);
  }

  /// Sets the latest quote from the embedding app for the live price marker.
  /// Historical candle values remain unchanged.
  void setExternalPrice(double? value) {
    if (_disposed) return;
    final price = value != null && value.isFinite && value > 0 ? value : null;
    if (bid == price) return;
    bid = price;
    notifyListeners();
  }

  /// Replaces the candle series when data is owned by the embedding app.
  void setExternalData(String name, int precision, List<ChartBar> values) {
    if (_disposed) return;
    final symbolChanged = name != symbol;
    if (!externalDataMode) _cancelRequests();
    _generation++;
    symbol = name;
    digits = precision.clamp(0, 10).toInt();
    _baseBars.clear();
    for (final bar in values) {
      if (!bar.open.isFinite ||
          !bar.high.isFinite ||
          !bar.low.isFinite ||
          !bar.close.isFinite ||
          bar.high < bar.low) continue;
      _baseBars[bar.time.millisecondsSinceEpoch] = bar;
    }
    loading = false;
    error = null;
    if (symbolChanged) {
      loadingOlder = false;
      noMore = false;
    }
    _historyStart = null;
    _rangeEnd = null;
    _rebuild();
    notifyListeners();
  }

  /// Changes the displayed timeframe without asking the reference app socket.
  void setExternalInterval(String value, {bool save = true}) {
    if (_disposed ||
        !ChartInterval.all.any((x) => x.label == value) ||
        value == interval.label) return;
    interval = ChartInterval.of(value);
    resetView(notify: false);
    _rebuild();
    notifyListeners();
    if (save) unawaited(savePreferences());
  }

  void selectInterval(String value, {bool save = true}) {
    if (_disposed ||
        value == interval.label ||
        !ChartInterval.all.any((x) => x.label == value)) return;
    if (externalDataMode) {
      setExternalInterval(value, save: save);
      return;
    }
    _cancelRequests(keepReturns: true);
    interval = ChartInterval.of(value);
    _reload();
    if (save) unawaited(savePreferences());
  }

  void _reload() {
    _baseBars.clear();
    _waitingTicks.clear();
    _historyStart = null;
    _rangeEnd = null;
    noMore = false;
    error = null;
    loadingOlder = false;
    replayEnd = null;
    resetView(notify: false);
    final cached = _cache[_cacheKey];
    if (cached != null) {
      for (final b in cached) {
        _baseBars[b.time.millisecondsSinceEpoch] = b;
      }
    }
    _rebuild();
    requestHistory();
  }

  void requestHistory() {
    if (_disposed || symbol.isEmpty || loading) return;
    loading = true;
    error = null;
    notifyListeners();
    _request('history', interval.source,
        DateTime.now().millisecondsSinceEpoch ~/ 1000, interval.historySeconds);
  }

  bool requestDateRange(DateTime from, DateTime to) {
    if (_disposed || loading || loadingOlder || symbol.isEmpty) return false;
    final start = from.toUtc().millisecondsSinceEpoch ~/ 1000;
    final end = to.toUtc().millisecondsSinceEpoch ~/ 1000;
    if (end <= start || end - start > interval.historySeconds * 4) return false;
    _rangeEnd = end;
    loadingOlder = true;
    error = null;
    _request('range', interval.source, end, end - start);
    notifyListeners();
    return true;
  }

  void requestOlder() {
    if (_disposed || loading || loadingOlder || noMore || _baseBars.isEmpty)
      return;
    if (externalDataMode) {
      if (!callback.canRequestOlderHistory) return;
      loadingOlder = true;
      error = null;
      callback.requestOlderHistory(_baseBars[_baseBars.firstKey()]!.time);
      notifyListeners();
      return;
    }
    loadingOlder = true;
    final first = _baseBars.firstKey()! ~/ 1000;
    final end = math.min(first, _historyStart ?? first) - 1;
    _request('older', interval.source, end, interval.historySeconds);
    notifyListeners();
  }

  /// Completes an older-history page supplied by an embedding application.
  void completeExternalHistoryPage({
    required bool hasMore,
    String? failure,
  }) {
    if (_disposed || !externalDataMode) return;
    loadingOlder = false;
    noMore = !hasMore;
    error = failure;
    notifyListeners();
  }

  void _request(String kind, String resolution, int end, int range) {
    final id = '${DateTime.now().microsecondsSinceEpoch}${_sequence++ % 1000}';
    // HomePage owns the response timeout and starts it after the socket send.
    _pending[id] = _Request(kind, _generation, end - range);
    callback.requestChartHistory(
      '$id|$resolution/$symbol:${end - range}-$end',
      this,
    );
  }

  void _cancelRequests({bool keepReturns = false}) {
    final ids = _pending.entries
        .where((e) => !keepReturns || e.value.kind != 'returns')
        .map((e) => e.key)
        .toList();
    for (final id in ids) {
      _pending.remove(id);
    }
    if (ids.isNotEmpty) callback.cancelChartRequests(ids);
    loading = false;
    loadingOlder = false;
  }

  static double? _number(dynamic x) {
    final n = x is num ? x.toDouble() : double.tryParse('$x');
    return n != null && n.isFinite ? n : null;
  }

  static DateTime? _time(dynamic x) {
    final n = _number(x);
    if (n == null || n <= 0 || n > 8640000000000000) return null;
    return DateTime.fromMillisecondsSinceEpoch(
        (n > 1000000000000 ? n : n * 1000).round(),
        isUtc: true);
  }

  static List<ChartBar> parseHistory(String body) {
    final data = jsonDecode(body);
    if (data is! Map) return [];
    final fields = ['t', 'o', 'h', 'l', 'c'].map((k) => data[k]).toList();
    if (fields.any((x) => x is! List)) return [];
    final lists = fields.cast<List>();
    final len = lists.map((x) => x.length).reduce(math.min);
    final result = <int, ChartBar>{};
    final volumeField = data['v'] ?? data['volume'] ?? data['vol'];
    final volumes = volumeField is List ? volumeField : const <dynamic>[];
    for (var i = 0; i < len; i++) {
      final t = _time(lists[0][i]);
      final o = _number(lists[1][i]),
          h = _number(lists[2][i]),
          l = _number(lists[3][i]),
          c = _number(lists[4][i]);
      if (t == null ||
          o == null ||
          h == null ||
          l == null ||
          c == null ||
          h < math.max(o, c) ||
          l > math.min(o, c) ||
          h < l) continue;
      final v = i < volumes.length ? _number(volumes[i]) : null;
      result[t.millisecondsSinceEpoch] =
          ChartBar(t, o, h, l, c, volume: v != null && v >= 0 ? v : null);
    }
    return result.values.toList()..sort((a, b) => a.time.compareTo(b.time));
  }

  @override
  void sendChartPayload(String message) {
    final split = message.indexOf('|');
    if (_disposed || split < 1) return;
    final req = _pending.remove(message.substring(0, split));
    if (req == null) return;
    if (req.generation != _generation) return;
    try {
      final incoming = parseHistory(message.substring(split + 1));
      if (req.kind == 'returns') {
        _daily = incoming;
        notifyListeners();
        return;
      }
      final previousCount = _baseBars.length;
      if (req.kind == 'history' && incoming.isNotEmpty) {
        // Fresh history replaces overlap in the cache; buffered real ticks are
        // replayed against the actual last broker candle, not a guessed phase.
        final cachedBars = _cache[_cacheKey];
        final cachedLiveBar =
            cachedBars == null || cachedBars.isEmpty ? null : cachedBars.last;
        final first = incoming.first.time.millisecondsSinceEpoch;
        _baseBars.removeWhere((k, v) => k >= first);
        for (final b in incoming) {
          _baseBars[b.time.millisecondsSinceEpoch] = b;
        }
        // A history response can lag behind the latest candles already held
        // by another chart controller (for example, the persistent Charts tab
        // versus a newly opened New Order chart). Preserve the entire cached
        // tail after the response, not only its final candle, or the candles
        // between the response and that final candle disappear from this view.
        final historyLastTime = incoming.last.time;
        if (cachedBars != null) {
          for (final cachedBar in cachedBars) {
            if (cachedBar.time.isAfter(historyLastTime)) {
              _baseBars[cachedBar.time.millisecondsSinceEpoch] = cachedBar;
            }
          }
        }
        if (cachedLiveBar != null) {
          final key = cachedLiveBar.time.millisecondsSinceEpoch;
          final historyBar = _baseBars[key];
          if (historyBar != null) {
            _baseBars[key] = ChartBar(
              historyBar.time,
              historyBar.open,
              math.max(historyBar.high, cachedLiveBar.high),
              math.min(historyBar.low, cachedLiveBar.low),
              cachedLiveBar.close,
              volume: historyBar.volume ?? cachedLiveBar.volume,
            );
          } else if (_baseBars.isEmpty ||
              cachedLiveBar.time.isAfter(_baseBars.values.last.time)) {
            _baseBars[key] = cachedLiveBar;
          }
        }
      } else {
        for (final b in incoming) {
          final key = b.time.millisecondsSinceEpoch;
          if (req.kind == 'history' || !_baseBars.containsKey(key))
            _baseBars[key] = b;
        }
      }
      if (req.kind == 'history') _flushTicks();
      _historyStart = math.min(_historyStart ?? req.end, req.end);
      if (req.kind == 'range' && incoming.isEmpty)
        error = 'No candles available for that date range';
      if (req.kind == 'older' && _baseBars.length == previousCount)
        noMore = true;
      if (req.kind == 'history' && _baseBars.isEmpty)
        error = 'No historical candles available';
      _cache[_cacheKey] = _baseBars.values.toList()
        ..sort((a, b) => a.time.compareTo(b.time));
      while (_cache.length > 20) {
        _cache.remove(_cache.keys.first);
      }
    } catch (_) {
      error = 'Invalid chart history response';
    }
    if (req.kind == 'history') {
      loading = false;
      _flushTicks();
      _cacheLiveLastBar();
    } else
      loadingOlder = false;
    if (_liveUpdatesPaused) {
      _pausedChanges = true;
    } else {
      _rebuild();
    }
    if (req.kind == 'range' && _rangeEnd != null) {
      final end = _rangeEnd! * 1000;
      final i = displayBars
          .lastIndexWhere((b) => b.time.millisecondsSinceEpoch <= end);
      if (i >= 0) {
        pan = (displayBars.length - 1 - i).toDouble();
      }
      _rangeEnd = null;
    }
    notifyListeners();
  }

  @override
  void sendChartQuote(String message) {
    if (_disposed || symbol.isEmpty) return;
    for (final m in RegExp(r'\(([^:()]+):([^()]*)\)').allMatches(message)) {
      if (m.group(1) != symbol) continue;
      final parts = m.group(2)!.split(',');
      if (parts.length < 3) continue;
      final price = _number(parts[0]);
      final incomingTime = _time(parts[2]);
      if (price == null || price <= 0 || incomingTime == null) continue;
      // Some feeds deliver timestamps out of order. Keep the candle clock
      // monotonic, but do not discard a valid newer price update.
      final time = _lastTick != null && incomingTime.isBefore(_lastTick!)
          ? _lastTick!
          : incomingTime;
      final nextAsk = _number(parts[1]);
      if (_lastTick == time && bid == price && ask == nextAsk) continue;
      bid = price;
      ask = nextAsk;
      _lastTick = time;
      if (loading) {
        if (_waitingTicks.length < 20000) _waitingTicks.add((time, price));
      } else {
        _applyTick(time, price);
      }
      // Coalesce busy tick streams, not data: every accepted tick updates OHLC.
      if (_liveUpdatesPaused) {
        _pausedChanges = true;
        continue;
      }
      _repaint ??=
          Timer(Duration(milliseconds: indicators.isEmpty ? 100 : 300), () {
        _repaint = null;
        if (_disposed) return;
        if (_liveUpdatesPaused) {
          _pausedChanges = true;
          return;
        }
        _rebuild();
        notifyListeners();
      });
    }
  }

  void _flushTicks() {
    for (final tick in _waitingTicks) {
      _applyTick(tick.$1, tick.$2);
    }
    _waitingTicks.clear();
  }

  void _cacheLiveLastBar() {
    if (_baseBars.isEmpty) return;
    final latest = _baseBars.values.last;
    final cached = _cache[_cacheKey];
    if (cached == null || cached.isEmpty) {
      _cache[_cacheKey] = _baseBars.values.toList(growable: true);
      return;
    }
    if (cached.last.time.isAtSameMomentAs(latest.time)) {
      cached[cached.length - 1] = latest;
    } else if (latest.time.isAfter(cached.last.time)) {
      cached.add(latest);
    } else {
      _cache[_cacheKey] = _baseBars.values.toList(growable: true);
    }
  }

  void _applyTick(DateTime time, double price) {
    // The standalone feed bridge sends 1-minute candles for every selection.
    // Aggregate from that base resolution into the active chart interval.
    final base = ChartInterval.base(
      externalDataMode ? '1' : interval.source,
    );
    final lastKey = _baseBars.lastKey();
    final anchor = lastKey == null ? null : _baseBars[lastKey]!.time;
    final t = base.bucket(time, anchor);
    final key = anchor != null && base.bucket(anchor, anchor) == t
        ? lastKey!
        : t.millisecondsSinceEpoch;
    // History and quote streams can have slightly different broker-clock
    // phases. A valid live quote must still update the active rightmost bar
    // when its timestamp buckets just before the last history bar.
    if (lastKey != null && key < lastKey) {
      final active = _baseBars[lastKey];
      if (active != null) _baseBars[lastKey] = active.update(price);
      _cacheLiveLastBar();
      return;
    }
    final old = _baseBars[key];
    _baseBars[key] =
        old?.update(price) ?? ChartBar(t, price, price, price, price);
    _cacheLiveLastBar();
  }

  void _rebuild() {
    final raw = _baseBars.values.toList();
    _sourceBars = raw;
    final base = ChartInterval.base(
      externalDataMode ? '1' : interval.source,
    );
    if (interval.label == base.label) {
      bars = raw;
    } else {
      final grouped = <int, ChartBar>{};
      for (final b in raw) {
        final t = interval.bucket(b.time, raw.first.time);
        final key = t.millisecondsSinceEpoch;
        final old = grouped[key];
        grouped[key] = old == null
            ? ChartBar(t, b.open, b.high, b.low, b.close, volume: b.volume)
            : ChartBar(t, old.open, math.max(old.high, b.high),
                math.min(old.low, b.low), b.close,
                volume: old.volume == null || b.volume == null
                    ? null
                    : old.volume! + b.volume!);
      }
      bars = grouped.values.toList();
    }
    displayBars = transformBars(bars, type,
        brickSize: (settings['brickSize'] as num).toDouble(),
        reversal: settings['reversal'] as int,
        lineBreak: settings['lineBreak'] as int,
        digits: digits);
    final input = type == 'columns' ? bars : displayBars;
    final effective = replayEnd == null
        ? input
        : input.take(replayEnd!.clamp(0, input.length).toInt()).toList();
    studies = [
      for (final name in indicators)
        if (indicatorNames.contains(name))
          computeIndicator(name, effective, period: periods[name])
    ];
    if (type == 'columns') studies = studies.where((s) => !s.overlay).toList();
  }

  void setIndicators(Iterable<String> names) {
    if (_disposed) return;
    final next = names.where(indicatorNames.contains).toSet().toList();
    if (next.length == indicators.length) {
      var unchanged = true;
      for (var i = 0; i < next.length; i++) {
        if (next[i] != indicators[i]) {
          unchanged = false;
          break;
        }
      }
      if (unchanged) return;
    }
    indicators = next;
    _rebuild();
    notifyListeners();
  }

  void setPeriod(String name, int value) {
    periods[name] = value.clamp(2, 200).toInt();
    _rebuild();
    notifyListeners();
    unawaited(savePreferences());
  }

  void setSetting(String key, Object value, {bool save = true}) {
    if (_disposed ||
        !chartDefaults.containsKey(key) ||
        key == 'chartType' && !chartTypes.containsKey(value)) return;
    _setSettingLocally(key, value);
    if (save) unawaited(savePreferences());
  }

  void _setSettingLocally(String key, Object value) {
    if (_disposed) return;
    final previous = settings[key];
    if (previous == value) return;
    settings[key] = value;
    if (key == 'scale' && previous != value) resetPriceScale(notify: false);
    if (key == 'chartType' ||
        key == 'brickSize' ||
        key == 'reversal' ||
        key == 'lineBreak') {
      replayEnd = null;
      resetView(notify: false);
      _rebuild();
    }
    notifyListeners();
  }

  void resetSettings() {
    settings
      ..clear()
      ..addAll(chartDefaults);
    resetView(notify: false);
    _rebuild();
    notifyListeners();
    unawaited(savePreferences());
  }

  @override
  void setChartTradingData(List<Map<String, dynamic>> values) {
    if (_disposed) return;
    orders = values;
    notifyListeners();
  }

  List<String> get returns {
    final price = bid ?? (bars.isEmpty ? null : bars.last.close);
    if (price == null) return List.filled(6, '--');
    final now = _lastTick ?? DateTime.now().toUtc();
    final midnight = DateTime.utc(now.year, now.month, now.day);
    return [
      for (final days in [0, 7, 30, 90, 180, 365])
        _returnAt(
            days == 0
                ? midnight.subtract(const Duration(seconds: 1))
                : now.subtract(Duration(days: days)),
            price)
    ];
  }

  String _returnAt(DateTime t, double price) {
    for (final b in _daily.reversed) {
      if (!b.time.isAfter(t) && b.close != 0) {
        final v = (price / b.close - 1) * 100;
        return '${v > 0 ? '+' : ''}${v.toStringAsFixed(2)}%';
      }
    }
    return '--';
  }

  void resetView({bool notify = true}) {
    pan = 0;
    zoom = 1;
    resetPriceScale(notify: false);
    if (notify) notifyListeners();
  }

  void updateView(double z, double p,
      {double? verticalZoom, double? verticalOffset}) {
    zoom = z.clamp(.15, 12).toDouble();
    pan = p.clamp(0, math.max(0, displayBars.length - 1)).toDouble();
    if (verticalZoom != null || verticalOffset != null) manualPriceRange = null;
    if (verticalZoom != null) priceZoom = verticalZoom.clamp(.2, 10).toDouble();
    if (verticalOffset != null) priceOffset = verticalOffset;
    notifyListeners();
  }

  void setReplay(int? end) {
    if ((replayEnd == null) != (end == null)) resetPriceScale(notify: false);
    replayEnd = end;
    pan = 0;
    _rebuild();
    notifyListeners();
  }

  void setDrawingTool(String? tool) {
    drawingTool = tool;
    notifyListeners();
  }

  void _snapshot() {
    _undo.add(List.of(drawings));
    if (_undo.length > 50) _undo.removeAt(0);
    _redo.clear();
  }

  void addDrawing(ChartDrawing d) {
    if (drawingsLocked) return;
    _snapshot();
    drawings.add(d);
    drawingTool = null;
    _drawingChanged();
  }

  void replaceDrawing(int index, ChartDrawing d) {
    if (drawingsLocked || index < 0 || index >= drawings.length) return;
    _snapshot();
    drawings[index] = d;
    _drawingChanged();
  }

  void removeDrawing(int index) {
    if (drawingsLocked || index < 0 || index >= drawings.length) return;
    _snapshot();
    drawings.removeAt(index);
    _drawingChanged();
  }

  void clearDrawings() {
    if (drawingsLocked) return;
    _snapshot();
    drawings.clear();
    _drawingChanged();
  }

  void undo() {
    if (drawingsLocked || _undo.isEmpty) return;
    _redo.add(List.of(drawings));
    drawings = _undo.removeLast();
    _drawingChanged();
  }

  void redo() {
    if (drawingsLocked || _redo.isEmpty) return;
    _undo.add(List.of(drawings));
    drawings = _redo.removeLast();
    _drawingChanged();
  }

  void toggleDrawings() {
    drawingsVisible = !drawingsVisible;
    notifyListeners();
  }

  void lockDrawings() {
    drawingsLocked = !drawingsLocked;
    notifyListeners();
  }

  void _drawingChanged() {
    notifyListeners();
    final key = _drawingKey;
    final value = jsonEncode(drawings.map((d) => d.toJson()).toList());
    unawaited(SharedPreferences.getInstance().then<void>((p) async {
      await p.setString(key, value);
    }));
  }

  Future<void> _loadDrawings() async {
    final key = _drawingKey;
    final prefs = await SharedPreferences.getInstance();
    if (_disposed || key != _drawingKey) return;
    try {
      final list = jsonDecode(prefs.getString(key) ?? '[]') as List;
      drawings = list
          .map(
              (x) => ChartDrawing.fromJson(Map<String, dynamic>.from(x as Map)))
          .toList();
      notifyListeners();
    } catch (_) {}
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _repaint?.cancel();
    _cancelRequests();
    callback.unregisterNativeChart(this);
    super.dispose();
  }
}

double chartBrickSize(List<ChartBar> source, double requested, int digits) {
  if (requested > 0 && requested.isFinite) return requested;
  final minimum = math.pow(10, -digits).toDouble();
  if (source.isEmpty) return minimum;
  final sample = source.take(15).toList();
  return math.max(
      sample.map((b) => b.high - b.low).reduce((a, b) => a + b) / sample.length,
      minimum);
}

/// Non-time-based series use sampled candle closes, never invented ticks.
List<ChartBar> transformBars(List<ChartBar> source, String type,
    {required double brickSize,
    required int reversal,
    required int lineBreak,
    required int digits}) {
  if (source.isEmpty) return [];
  if (type == 'heikin') {
    final out = <ChartBar>[];
    for (final b in source) {
      final c = (b.open + b.high + b.low + b.close) / 4;
      final o = out.isEmpty
          ? (b.open + b.close) / 2
          : (out.last.open + out.last.close) / 2;
      out.add(ChartBar(b.time, o, math.max(b.high, math.max(o, c)),
          math.min(b.low, math.min(o, c)), c,
          volume: b.volume));
    }
    return out;
  }
  if (type == 'columns')
    return [
      for (var i = 0; i < source.length; i++)
        ChartBar(
            source[i].time,
            0,
            math.max(
                0.0,
                i == 0
                    ? source[i].close - source[i].open
                    : source[i].close - source[i - 1].close),
            math.min(
                0.0,
                i == 0
                    ? source[i].close - source[i].open
                    : source[i].close - source[i - 1].close),
            i == 0
                ? source[i].close - source[i].open
                : source[i].close - source[i - 1].close,
            volume: source[i].volume)
    ];
  if (!['renko', 'break', 'kagi', 'point'].contains(type)) return source;
  final size = chartBrickSize(source, brickSize, digits);
  final out = <ChartBar>[];
  double last = source.first.close;
  int direction = 0;
  void emit(ChartBar b, double o, double c) {
    out.add(ChartBar(b.time, o, math.max(o, c), math.min(o, c), c,
        volume: b.volume));
    last = c;
  }

  for (final b in source.skip(1)) {
    final d = b.close - last;
    final sign = d >= 0 ? 1 : -1;
    if (type == 'break') {
      final look = out.reversed.take(lineBreak.clamp(1, 10).toInt()).toList();
      final hi = look.isEmpty ? last : look.map((x) => x.high).reduce(math.max);
      final lo = look.isEmpty ? last : look.map((x) => x.low).reduce(math.min);
      if ((direction >= 0 && b.close > last) ||
          (direction <= 0 && b.close < last) ||
          (direction > 0 && b.close < lo) ||
          (direction < 0 && b.close > hi)) {
        emit(b, last, b.close);
        direction = sign;
      }
      continue;
    }
    if (type == 'kagi') {
      if (direction == 0) {
        if (d.abs() >= size) {
          emit(b, last, b.close);
          direction = sign;
        }
      } else if (sign == direction && d.abs() > 0) {
        final old = out.removeLast();
        emit(b, old.open, b.close);
      } else if (sign != direction && d.abs() >= size) {
        emit(b, last, b.close);
        direction = sign;
      }
      continue;
    }
    final threshold = direction != 0 && sign != direction
        ? size * (type == 'point' ? reversal.clamp(1, 10) : 2)
        : size;
    if (d.abs() < threshold) continue;
    final count = math.min(500, (d.abs() / size).floor());
    if (type == 'point') {
      if (direction != 0 && sign == direction && out.isNotEmpty) {
        final old = out.removeLast();
        emit(b, old.open, last + sign * count * size);
      } else {
        emit(b, last, last + sign * count * size);
      }
      direction = sign;
      continue;
    }
    if (direction != 0 && direction != sign) {
      last += sign * size;
    }
    for (var j = 0;
        j < (direction != 0 && direction != sign ? count - 1 : count);
        j++) {
      emit(b, last, last + sign * size);
    }
    direction = sign;
  }
  return out;
}
