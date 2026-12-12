import 'package:intl/intl.dart';

String compactNumber(num value, {String prefix = r'$'}) =>
    NumberFormat.compactCurrency(
      symbol: prefix,
      decimalDigits: 2,
    ).format(value);
String priceText(num value) => NumberFormat.currency(
  symbol: r'$',
  decimalDigits: value >= 1 ? 2 : 6,
).format(value);
String percentText(num value) =>
    '${value >= 0 ? '+' : ''}${value.toStringAsFixed(2)}%';
