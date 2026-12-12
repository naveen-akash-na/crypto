import 'package:material_ui/material_ui.dart';

class Appcolors {
  static const Color appTheme = Color.fromARGB(255, 245, 87, 87);
  static const Color background = Color.fromARGB(255, 0, 0, 0);
  static const Color card = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE8EAF1);
  static const Color primaryText = Color.fromARGB(255, 255, 255, 255);
  static const Color secondaryText = Color(0xFF777B8B);
  static const Color positive = Color(0xFF159B70);
  static const Color negative = Color(0xFFE05260);
  static const Color chart = Color.fromARGB(255, 113, 87, 245);

  static bool isDark(BuildContext context) =>
      MediaQuery.platformBrightnessOf(context) == Brightness.dark;
  static Color backgroundFor(BuildContext context) =>
      isDark(context) ? const Color(0xFF11131A) : background;
  static Color cardFor(BuildContext context) =>
      isDark(context) ? const Color(0xFF1D2029) : card;
  static Color borderFor(BuildContext context) =>
      isDark(context) ? const Color(0xFF343845) : border;
  static Color primaryTextFor(BuildContext context) =>
      isDark(context) ? const Color(0xFFF4F5F8) : primaryText;
  static Color secondaryTextFor(BuildContext context) =>
      isDark(context) ? const Color(0xFFADB1BE) : secondaryText;
}
