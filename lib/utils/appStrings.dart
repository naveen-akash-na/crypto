import 'dart:convert';

import 'package:flutter/services.dart';

class AppStrings {
  AppStrings._();

  static const _assetPath = 'assets/language/lang.json';
  static Map<String, String> _values = const {};

  static Future<void> load() async {
    final decoded = jsonDecode(await rootBundle.loadString(_assetPath));
    if (decoded is! Map) {
      throw const FormatException('Language asset must contain a JSON object.');
    }
    _values = decoded.map((key, value) => MapEntry('$key', '$value'));
  }

  static String text(String key, {Map<String, Object?> values = const {}}) {
    var result = _values[key] ?? key;
    for (final entry in values.entries) {
      result = result.replaceAll('{${entry.key}}', '${entry.value}');
    }
    return result;
  }
}
