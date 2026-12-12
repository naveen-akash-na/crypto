import 'package:flutter/material.dart';

/// Logical design-unit scaling used by the reusable chart and its sheets.
class SizeConfig {
  static double _scale = 1;

  static void bind(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    _scale = (width / 390).clamp(.82, 1.35).toDouble();
  }

  static double ui(num value) => value.toDouble() * _scale;
  static double font(num value) => value.toDouble() * _scale;
  static double widgetHeight(num value) => ui(value);
}
