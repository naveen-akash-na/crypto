import 'size.dart';
import 'package:reusable_trading_chart/styles/Colors.dart';
import 'package:flutter/material.dart';

class FontUtil {
  static const double fontSize10 = 11;
  static const double fontSize10_5 = 11.5;
  static const double fontSize11 = 12;
  static const double fontSize11_5 = 12.5;
  static const double fontSize12 = 13;
  static const double fontSize12_5 = 13.5;
  static const double fontSize13 = 14;
  static const double fontSize13_5 = 14.5;
  static const double fontSize14 = 15;
  static const double fontSize15 = 15;
  static const double fontSize16 = 16;
  static const double fontSize17 = 17;
  static const double fontSize17_5 = 17.5;
  static const double fontSize18 = 18;
  static const double fontSize20 = 20;
  static const double fontSize21 = 21;
  static const double fontSize22 = 22;
  static const double fontSize25 = 25;
  static const double fontSize30 = 30;

  static TextStyle GetStyle({
    double fontSize = fontSize14,
    Color? color,
    FontWeight fontWeight = FontWeight.w500,
  }) {
    return TextStyle(
      fontFamily: "Inter",
      fontSize: SizeConfig.font(fontSize),
      color: color ?? Appcolor.grey1,
      decoration: TextDecoration.none,
      fontWeight: fontWeight,
      fontVariations: [FontVariation('wght', fontWeight.value.toDouble())],
      letterSpacing: SizeConfig.ui(0.1),
    );
  }

  static TextStyle GetStyleLS(
      {double fontSize = fontSize14,
      Color? color,
      FontWeight fontWeight = FontWeight.w500,
      double letterSpacing = 1}) {
    return TextStyle(
      fontFamily: "Inter",
      fontSize: SizeConfig.font(fontSize),
      color: color ?? Appcolor.grey1,
      fontWeight: fontWeight,
      fontVariations: [FontVariation('wght', fontWeight.value.toDouble())],
      decoration: TextDecoration.none,
      letterSpacing: SizeConfig.ui(letterSpacing),
    );
  }

  static TextStyle GetStyleRegular(
      {double fontSize = fontSize14, Color? color, double height = 1}) {
    return TextStyle(
      fontFamily: "Inter",
      fontSize: SizeConfig.font(fontSize),
      decoration: TextDecoration.none,
      color: color ?? Appcolor.grey1,
      height: height,
      fontVariations: [FontVariation('wght', FontWeight.w400.value.toDouble())],
    );
  }

  static TextStyle GetStyleMedium(
      {double fontSize = fontSize14, Color? color, double height = 1}) {
    return TextStyle(
        fontFamily: "Inter",
        fontSize: SizeConfig.font(fontSize),
        fontWeight: FontWeight.w700,
        fontVariations: [
          FontVariation('wght', FontWeight.w700.value.toDouble())
        ],
        color: color ?? Appcolor.grey1,
        height: height,
        decoration: TextDecoration.none);
  }

  static TextStyle GetStyleBold({double fontSize = fontSize14, Color? color}) {
    return TextStyle(
      fontFamily: "Inter",
      fontSize: SizeConfig.font(fontSize),
      fontWeight: FontWeight.bold,
      fontVariations: [FontVariation('wght', FontWeight.w700.value.toDouble())],
      decoration: TextDecoration.none,
      color: color ?? Appcolor.grey1,
    );
  }
}
