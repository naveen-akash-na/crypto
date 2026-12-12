import 'package:flutter/material.dart';
import 'package:get/get.dart';

class Appcolor {
  static final RxBool darkModeEnabled = false.obs;
  static const red = Color.fromARGB(255, 245, 87, 87);
  static const selectedFilterBlue = Color(0xff124bff);
  static const check = Color(0xff020202);
  static Color get black =>
      darkModeEnabled.value ? const Color(0xffeceef4) : Colors.black;
  static Color get bordercolor =>
      darkModeEnabled.value ? const Color(0xff353945) : const Color(0xffe8e4e4);
  static Color get grry =>
      darkModeEnabled.value ? const Color(0xff22252e) : const Color(0xfff1f5f7);
  static const drawerback = Color(0xff4e4e4e);
  static Color greeen = const Color(0xff47d463);
  static const watchlistChartColor = Color(0xff009534);
  static const greeen1 = Color(0xff009534);
  static Color get grey1 =>
      darkModeEnabled.value ? const Color(0xffe1e4ec) : const Color(0xff474c62);
  static Color get grey1Light =>
      darkModeEnabled.value ? const Color(0xffb9bfce) : const Color(0xff626e89);
  static Color get grey2 =>
      darkModeEnabled.value ? const Color(0xffaeb4c2) : const Color(0xffa8a9b7);
  static const Color grey3 = Color(0xffffffff);
  static Color get grey4 =>
      darkModeEnabled.value ? const Color(0xff9ba3b2) : const Color(0xff879297);
  static Color get grey5 =>
      darkModeEnabled.value ? const Color(0xff30343e) : const Color(0xffefeff4);
  static Color get bgColor =>
      darkModeEnabled.value ? const Color(0xff171a22) : Colors.white;
  static Color get loginBackgroundColor =>
      darkModeEnabled.value ? const Color(0xff171a22) : const Color(0xffeaf3fa);
  static Color get bottomNavBackground =>
      darkModeEnabled.value ? const Color(0xff20232c) : const Color(0xfffafbfc);
  static Color get bgColor2 =>
      darkModeEnabled.value ? const Color(0xff30343f) : const Color(0xffe5e5ed);
  static Color get surfaceColor =>
      darkModeEnabled.value ? const Color(0xff242832) : Colors.white;
  static Color get dividerColor =>
      darkModeEnabled.value ? const Color(0xff3b3e47) : const Color(0xffaeaeaf);
  static const popdivider = Color(0xffdedede);

  static Color adjustColor(Color color) => Color.fromRGBO(
        (color.red + 13).clamp(0, 255),
        (color.green - 61).clamp(0, 255),
        (color.blue - 50).clamp(0, 255),
        1,
      );
}
