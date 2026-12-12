import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lightweight translations can be supplied by the host application.
class Language {
  static SharedPreferences? prefs;
  static String Function(String key, String fallback)? translator;
  static String get cancel => t('cancel', 'Cancel');
  static String get remove => t('remove', 'Remove');

  static String t(String key, String fallback) =>
      translator?.call(key, fallback) ?? fallback;
}
