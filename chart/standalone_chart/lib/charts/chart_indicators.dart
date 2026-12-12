import 'dart:math' as math;
import 'chart_models.dart';

const indicatorNames = <String>[
  'Moving Average',
  'Exponential Moving Average',
  'Weighted Moving Average',
  'Double EMA',
  'Triple EMA',
  'Hull MA',
  'Arnaud Legoux Moving Average',
  'Least Squares Moving Average',
  'MA Cross',
  'Ichimoku Cloud',
  'Parabolic SAR',
  'Aroon',
  'Directional Movement Index',
  'Williams Alligator',
  'ZigZag',
  'Linear Regression Curve',
  'MACD',
  'RSI',
  'Stochastic',
  'Stochastic RSI',
  'Awesome Oscillator',
  'Chande Momentum Oscillator',
  'Commodity Channel Index',
  'Coppock Curve',
  'Know Sure Thing',
  'Momentum',
  'Price Oscillator',
  'Relative Vigor Index',
  'Relative Volatility Index',
  'SMI Ergodic Indicator/Oscillator',
  'TRIX',
  'True Strength Indicator',
  'Williams %R',
  'Balance of Power',
  'Average True Range',
  'Bollinger Bands',
  'Bollinger Bands %B',
  'Bollinger Bands Width',
  'Chande Kroll Stop',
  'Choppiness Index',
  'Donchian Channels',
  'Envelope',
  'Keltner Channels',
  'Mass Index',
];

class IndicatorSeries {
  const IndicatorSeries(this.label, this.values, {this.histogram = false});
  final String label;
  final List<double?> values;
  final bool histogram;
}

class IndicatorResult {
  const IndicatorResult(this.name, this.overlay, this.series,
      {this.levels = const []});
  final String name;
  final bool overlay;
  final List<IndicatorSeries> series;
  final List<double> levels;
}

typedef _S = List<double?>;
_S _empty(int n) => List<double?>.filled(n, null);
_S _map(_S a, double? Function(double) f) =>
    [for (final x in a) x == null ? null : f(x)];
_S _combine(_S a, _S b, double? Function(double, double) f) => [
      for (var i = 0; i < a.length; i++)
        a[i] == null || b[i] == null ? null : f(a[i]!, b[i]!)
    ];
double? _div(double a, double b) => b.abs() < 1e-15 ? null : a / b;
_S _rolling(_S a, int n, double? Function(List<double>) f) {
  n = math.max(1, n);
  final out = _empty(a.length);
  for (var i = n - 1; i < a.length; i++) {
    final w = a.sublist(i - n + 1, i + 1);
    if (w.every((x) => x != null)) out[i] = f(w.cast<double>());
  }
  return out;
}

double _sum(List<double> x) => x.fold(0.0, (a, b) => a + b);
double _mean(List<double> x) => _sum(x) / x.length;
double _sd(List<double> x) {
  final m = _mean(x);
  return math.sqrt(x.fold(0.0, (s, v) => s + (v - m) * (v - m)) / x.length);
}

_S _sma(_S a, int n) => _rolling(a, n, _mean);
_S _wma(_S a, int n) => _rolling(a, n, (x) {
      var total = 0.0;
      for (var i = 0; i < x.length; i++) {
        total += x[i] * (i + 1);
      }
      return total / (x.length * (x.length + 1) / 2);
    });
_S _ema(_S a, int n, {bool wild = false}) {
  n = math.max(1, n);
  final out = _empty(a.length);
  final seed = <double>[];
  double? prev;
  final k = wild ? 1 / n : 2 / (n + 1);
  for (var i = 0; i < a.length; i++) {
    final x = a[i];
    if (x == null) {
      seed.clear();
      prev = null;
      continue;
    }
    if (prev == null) {
      seed.add(x);
      if (seed.length < n) continue;
      prev = _mean(seed);
    } else {
      prev = prev + (x - prev) * k;
    }
    out[i] = prev;
  }
  return out;
}

_S _delta(_S a, int n) => [
      for (var i = 0; i < a.length; i++)
        i < n || a[i] == null || a[i - n] == null ? null : a[i]! - a[i - n]!
    ];
_S _roc(_S a, int n) => [
      for (var i = 0; i < a.length; i++)
        i < n || a[i] == null || a[i - n] == null || a[i - n] == 0
            ? null
            : (a[i]! / a[i - n]! - 1) * 100
    ];
_S _min(_S a, int n) => _rolling(a, n, (x) => x.reduce(math.min));
_S _max(_S a, int n) => _rolling(a, n, (x) => x.reduce(math.max));
_S _shift(_S a, int n) => [
      for (var i = 0; i < a.length; i++)
        i - n < 0 || i - n >= a.length ? null : a[i - n]
    ];
_S _add(_S a, _S b) => _combine(a, b, (x, y) => x + y);
_S _sub(_S a, _S b) => _combine(a, b, (x, y) => x - y);
_S _mul(_S a, double m) => _map(a, (x) => x * m);
_S _ratio(_S a, _S b, {double multiplier = 1}) =>
    _combine(a, b, (x, y) => y == 0 ? null : x / y * multiplier);
_S _rsi(_S c, int n) {
  final d = _delta(c, 1),
      u = _ema(_map(d, (x) => math.max(0.0, x)), n, wild: true),
      dn = _ema(_map(d, (x) => math.max(0.0, -x)), n, wild: true);
  return _combine(
      u,
      dn,
      (a, b) => a == 0 && b == 0
          ? 50
          : b == 0
              ? 100
              : 100 - 100 / (1 + a / b));
}

_S _stoch(_S c, _S h, _S l, int n) =>
    _ratio(_sub(c, _min(l, n)), _sub(_max(h, n), _min(l, n)), multiplier: 100);
int indicatorDefaultPeriod(String name) {
  switch (name) {
    case 'Moving Average':
    case 'Exponential Moving Average':
    case 'Weighted Moving Average':
    case 'Bollinger Bands':
    case 'Bollinger Bands %B':
    case 'Bollinger Bands Width':
    case 'Donchian Channels':
    case 'Envelope':
    case 'Keltner Channels':
      return 20;
    case 'CCI':
    case 'Commodity Channel Index':
      return 20;
    case 'Momentum':
    case 'Coppock Curve':
      return 10;
    case 'MACD':
    case 'Price Oscillator':
      return 12;
    case 'Mass Index':
      return 25;
    case 'Ichimoku Cloud':
      return 9;
    case 'Williams Alligator':
      return 13;
    case 'Awesome Oscillator':
      return 5;
    case 'TRIX':
      return 15;
    default:
      return 14;
  }
}

/// Pure OHLC calculations. Missing warm-up data is null, not zero. No volume
/// indicators are offered. Fixed secondary periods follow common defaults.
IndicatorResult computeIndicator(String name, List<ChartBar> b, {int? period}) {
  final n = (period ?? indicatorDefaultPeriod(name)).clamp(2, 200).toInt();
  final c = <double?>[for (final x in b) x.close],
      o = <double?>[for (final x in b) x.open],
      h = <double?>[for (final x in b) x.high],
      l = <double?>[for (final x in b) x.low];
  final hl = _mul(_add(h, l), .5), typ = _mul(_add(_add(h, l), c), 1 / 3);
  final tr = <double?>[
    for (var i = 0; i < b.length; i++)
      i == 0
          ? b[i].high - b[i].low
          : math.max(
              b[i].high - b[i].low,
              math.max((b[i].high - b[i - 1].close).abs(),
                  (b[i].low - b[i - 1].close).abs()))
  ];
  final atr = _ema(tr, n, wild: true);
  IndicatorResult result(List<IndicatorSeries> s,
          {bool overlay = false, List<double> levels = const []}) =>
      IndicatorResult(name, overlay, s, levels: levels);
  IndicatorResult one(_S a,
          {bool overlay = false,
          List<double> levels = const [],
          bool hist = false}) =>
      result([IndicatorSeries(name, a, histogram: hist)],
          overlay: overlay, levels: levels);
  IndicatorSeries s(String label, _S a, {bool hist = false}) =>
      IndicatorSeries(label, a, histogram: hist);
  final sma = _sma(c, n), ema = _ema(c, n);
  switch (name) {
    case 'Moving Average':
      {
        return one(sma, overlay: true);
      }
    case 'Exponential Moving Average':
      {
        return one(ema, overlay: true);
      }
    case 'Weighted Moving Average':
      {
        return one(_wma(c, n), overlay: true);
      }
    case 'Double EMA':
      {
        return one(_sub(_mul(ema, 2), _ema(ema, n)), overlay: true);
      }
    case 'Triple EMA':
      {
        final e2 = _ema(ema, n);
        return one(_add(_sub(_mul(ema, 3), _mul(e2, 3)), _ema(e2, n)),
            overlay: true);
      }
    case 'Hull MA':
      {
        return one(
            _wma(_sub(_mul(_wma(c, math.max(1, n ~/ 2)), 2), _wma(c, n)),
                math.sqrt(n).round()),
            overlay: true);
      }
    case 'Arnaud Legoux Moving Average':
      {
        return one(
            _rolling(c, n, (x) {
              final m = .85 * (n - 1), sig = n / 6;
              var a = 0.0, w = 0.0;
              for (var i = 0; i < n; i++) {
                final weight = math.exp(-math.pow(i - m, 2) / (2 * sig * sig));
                a += weight * x[i];
                w += weight;
              }
              return a / w;
            }),
            overlay: true);
      }
    case 'Least Squares Moving Average':
    case 'Linear Regression Curve':
      {
        return one(
            _rolling(c, n, (x) {
              final mx = (n - 1) / 2, my = _mean(x);
              var top = 0.0, bot = 0.0;
              for (var i = 0; i < n; i++) {
                top += (i - mx) * (x[i] - my);
                bot += (i - mx) * (i - mx);
              }
              return my + top / bot * (n - 1 - mx);
            }),
            overlay: true);
      }
    case 'MA Cross':
      {
        return result([s('Fast', sma), s('Slow', _sma(c, n * 2))],
            overlay: true);
      }
    case 'Ichimoku Cloud':
      {
        final t = _mul(_add(_max(h, n), _min(l, n)), .5),
            k = _mul(_add(_max(h, 26), _min(l, 26)), .5);
        return result([
          s('Tenkan', t),
          s('Kijun', k),
          s('Span A (+26)', _shift(_mul(_add(t, k), .5), 26)),
          s('Span B (+26)',
              _shift(_mul(_add(_max(h, 52), _min(l, 52)), .5), 26)),
          s('Chikou (-26)', _shift(c, -26))
        ], overlay: true);
      }
    case 'Parabolic SAR':
      {
        final out = _empty(b.length);
        if (b.length > 1) {
          var up = b[1].close >= b[0].close;
          var sar = up ? b[0].low : b[0].high;
          var ep = up ? b[0].high : b[0].low;
          var af = .02;
          for (var i = 1; i < b.length; i++) {
            sar += af * (ep - sar);
            if (up) {
              sar = math.min(sar, b[i - 1].low);
              if (i > 1) sar = math.min(sar, b[i - 2].low);
              if (b[i].low < sar) {
                up = false;
                sar = ep;
                ep = b[i].low;
                af = .02;
              } else if (b[i].high > ep) {
                ep = b[i].high;
                af = math.min(.2, af + .02);
              }
            } else {
              sar = math.max(sar, b[i - 1].high);
              if (i > 1) sar = math.max(sar, b[i - 2].high);
              if (b[i].high > sar) {
                up = true;
                sar = ep;
                ep = b[i].high;
                af = .02;
              } else if (b[i].low < ep) {
                ep = b[i].low;
                af = math.min(.2, af + .02);
              }
            }
            out[i] = sar;
          }
        }
        return one(out, overlay: true);
      }
    case 'Aroon':
      {
        final up = _rolling(
                h, n + 1, (x) => 100 * x.lastIndexOf(x.reduce(math.max)) / n),
            dn = _rolling(
                l, n + 1, (x) => 100 * x.lastIndexOf(x.reduce(math.min)) / n);
        return result([s('Up', up), s('Down', dn)], levels: [0, 100]);
      }
    case 'Directional Movement Index':
      {
        final plus = _empty(b.length), minus = _empty(b.length);
        for (var i = 1; i < b.length; i++) {
          final u = b[i].high - b[i - 1].high, d = b[i - 1].low - b[i].low;
          plus[i] = u > d && u > 0 ? u : 0;
          minus[i] = d > u && d > 0 ? d : 0;
        }
        final p = _ratio(_ema(plus, n, wild: true), atr, multiplier: 100),
            m = _ratio(_ema(minus, n, wild: true), atr, multiplier: 100),
            adx = _ema(
                _ratio(_map(_sub(p, m), (x) => x.abs()), _add(p, m),
                    multiplier: 100),
                n,
                wild: true);
        return result([s('+DI', p), s('-DI', m), s('ADX', adx)], levels: [25]);
      }
    case 'Williams Alligator':
      {
        return result([
          s('Jaw', _shift(_ema(hl, n, wild: true), 8)),
          s('Teeth', _shift(_ema(hl, 8, wild: true), 5)),
          s('Lips', _shift(_ema(hl, 5, wild: true), 3))
        ], overlay: true);
      }
    case 'ZigZag':
      {
        final out = _empty(b.length);
        if (b.length > 2) {
          var pivot = 0, dir = 0;
          out[0] = c[0];
          for (var i = 1; i < b.length; i++) {
            final threshold = (atr[i] ?? tr[i] ?? 0) * 2;
            if (threshold <= 0) continue;
            final move = b[i].close - b[pivot].close;
            if (dir == 0 && move.abs() >= threshold) {
              dir = move > 0 ? 1 : -1;
              pivot = i;
            } else if (dir > 0 && move > 0 || dir < 0 && move < 0) {
              pivot = i;
            } else if (dir != 0 && move.abs() >= threshold) {
              out[pivot] = c[pivot];
              dir = -dir;
              pivot = i;
            }
          }
          out[pivot] = c[pivot];
        }
        return one(out, overlay: true);
      }
    case 'MACD':
      {
        final macd = _sub(ema, _ema(c, 26)), signal = _ema(macd, 9);
        return result([
          s('MACD', macd),
          s('Signal', signal),
          s('Histogram', _sub(macd, signal), hist: true)
        ], levels: [
          0
        ]);
      }
    case 'RSI':
      {
        return one(_rsi(c, n), levels: [30, 70]);
      }
    case 'Stochastic':
      {
        final k = _sma(_stoch(c, h, l, n), 3);
        return result([s('%K', k), s('%D', _sma(k, 3))], levels: [20, 80]);
      }
    case 'Stochastic RSI':
      {
        final r = _rsi(c, n), k = _sma(_stoch(r, r, r, n), 3);
        return result([s('%K', k), s('%D', _sma(k, 3))], levels: [20, 80]);
      }
    case 'Awesome Oscillator':
      {
        return one(_sub(_sma(hl, n), _sma(hl, 34)), hist: true, levels: [0]);
      }
    case 'Chande Momentum Oscillator':
      {
        final d = _delta(c, 1),
            u = _rolling(_map(d, (x) => math.max(0.0, x)), n, _sum),
            dn = _rolling(_map(d, (x) => math.max(0.0, -x)), n, _sum);
        return one(_ratio(_sub(u, dn), _add(u, dn), multiplier: 100),
            levels: [-50, 50]);
      }
    case 'Commodity Channel Index':
      {
        final m = _sma(typ, n);
        final dev = _rolling(typ, n, (x) {
          final a = _mean(x);
          return _mean(x.map((v) => (v - a).abs()).toList());
        });
        return one(_ratio(_sub(typ, m), _mul(dev, .015)), levels: [-100, 100]);
      }
    case 'Coppock Curve':
      {
        return one(_wma(_add(_roc(c, 14), _roc(c, 11)), n), levels: [0]);
      }
    case 'Know Sure Thing':
      {
        final k = _add(
            _add(_sma(_roc(c, 10), n), _mul(_sma(_roc(c, 15), 10), 2)),
            _add(_mul(_sma(_roc(c, 20), 10), 3),
                _mul(_sma(_roc(c, 30), 15), 4)));
        return result([s('KST', k), s('Signal', _sma(k, 9))], levels: [0]);
      }
    case 'Momentum':
      {
        return one(_delta(c, n), levels: [0]);
      }
    case 'Price Oscillator':
      {
        return one(_ratio(_sub(ema, _ema(c, 26)), _ema(c, 26), multiplier: 100),
            levels: [0]);
      }
    case 'Relative Vigor Index':
      {
        _S sw(_S a) =>
            _rolling(a, 4, (x) => (x[0] + 2 * x[1] + 2 * x[2] + x[3]) / 6);
        final v = _ratio(_sma(sw(_sub(c, o)), n), _sma(sw(_sub(h, l)), n));
        return result([s('RVI', v), s('Signal', sw(v))], levels: [0]);
      }
    case 'Relative Volatility Index':
      {
        final sd = _rolling(c, n, _sd), d = _delta(c, 1);
        final u = _combine(sd, d, (x, y) => y > 0 ? x : 0),
            dn = _combine(sd, d, (x, y) => y <= 0 ? x : 0);
        final a = _ema(u, 14), z = _ema(dn, 14);
        return one(_ratio(a, _add(a, z), multiplier: 100), levels: [20, 80]);
      }
    case 'SMI Ergodic Indicator/Oscillator':
    case 'True Strength Indicator':
      {
        final d = _delta(c, 1);
        final v = _ratio(_ema(_ema(d, 25), n),
                _ema(_ema(_map(d, (x) => x.abs()), 25), n),
                multiplier: 100),
            signal = _ema(v, 7);
        return result([
          s('Value', v),
          s('Signal', signal),
          if (name.startsWith('SMI'))
            s('Oscillator', _sub(v, signal), hist: true)
        ], levels: [
          0
        ]);
      }
    case 'TRIX':
      {
        final v = _roc(_ema(_ema(ema, n), n), 1);
        return result([s('TRIX', v), s('Signal', _ema(v, 9))], levels: [0]);
      }
    case 'Williams %R':
      {
        return one(
            _sub(_stoch(c, h, l, n), List<double?>.filled(c.length, 100)),
            levels: [-80, -20]);
      }
    case 'Balance of Power':
      {
        return one(_ratio(_sub(c, o), _sub(h, l)), levels: [0]);
      }
    case 'Average True Range':
      {
        return one(atr);
      }
    case 'Bollinger Bands':
    case 'Bollinger Bands %B':
    case 'Bollinger Bands Width':
      {
        final sd = _mul(_rolling(c, n, _sd), 2),
            upper = _add(sma, sd),
            lower = _sub(sma, sd);
        if (name == 'Bollinger Bands %B')
          return one(_ratio(_sub(c, lower), _sub(upper, lower)),
              levels: [0, 1]);
        if (name == 'Bollinger Bands Width')
          return one(_ratio(_sub(upper, lower), sma, multiplier: 100));
        return result([s('Upper', upper), s('Middle', sma), s('Lower', lower)],
            overlay: true);
      }
    case 'Chande Kroll Stop':
      {
        return result([
          s('Long stop', _max(_sub(_max(h, n), _mul(atr, 3)), 9)),
          s('Short stop', _min(_add(_min(l, n), _mul(atr, 3)), 9))
        ], overlay: true);
      }
    case 'Choppiness Index':
      {
        final ratio =
            _ratio(_rolling(tr, n, _sum), _sub(_max(h, n), _min(l, n)));
        return one(
            _map(ratio, (x) => x <= 0 ? null : 100 * math.log(x) / math.log(n)),
            levels: [38.2, 61.8]);
      }
    case 'Donchian Channels':
      {
        final hi = _max(h, n), lo = _min(l, n);
        return result([
          s('Upper', hi),
          s('Middle', _mul(_add(hi, lo), .5)),
          s('Lower', lo)
        ], overlay: true);
      }
    case 'Envelope':
      {
        return result([
          s('Upper', _mul(sma, 1.025)),
          s('Middle', sma),
          s('Lower', _mul(sma, .975))
        ], overlay: true);
      }
    case 'Keltner Channels':
      {
        return result([
          s('Upper', _add(ema, _mul(atr, 2))),
          s('Middle', ema),
          s('Lower', _sub(ema, _mul(atr, 2)))
        ], overlay: true);
      }
    case 'Mass Index':
      {
        final e = _ema(_sub(h, l), 9);
        return one(_rolling(_ratio(e, _ema(e, 9)), n, _sum),
            levels: [26.5, 27]);
      }
    default:
      {
        return one(_empty(b.length));
      }
  }
}
