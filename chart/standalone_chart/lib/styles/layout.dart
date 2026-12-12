import 'package:flutter/material.dart';
import 'Colors.dart';
import 'size.dart';

/// Shared horizontal gutter for full-page app content.
double get appPageHorizontalPadding => SizeConfig.ui(5.0);

/// Shared content gutter for bottom sheets and popup dialogs.
double get appSheetHorizontalPadding => SizeConfig.ui(18);

/// Vertical space reserved for the persistent bottom navigation.
double get appBottomBarHeight => SizeConfig.widgetHeight(64.0);
double get tradeListRowHeight => SizeConfig.widgetHeight(64.0);

/// Dismiss only the popup owning this context, never the underlying page.
bool closeAppPopup(BuildContext context) {
  if (!context.mounted) return false;
  final route = ModalRoute.of(context);
  if (route is! PopupRoute || !route.isCurrent) return false;
  final navigator = route.navigator;
  if (navigator == null) return false;
  navigator.pop();
  return true;
}

class AppSheetCloseButton extends StatelessWidget {
  const AppSheetCloseButton({super.key});

  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    return IconButton(
      tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
      onPressed: () => closeAppPopup(context),
      constraints: BoxConstraints.tightFor(
          width: SizeConfig.ui(44), height: SizeConfig.ui(44)),
      padding: EdgeInsets.zero,
      icon: Icon(Icons.close_rounded,
          size: SizeConfig.ui(20), color: Appcolor.grey1),
    );
  }
}

Widget appSheetTitleWithClose(Widget title) => Row(
      children: [Expanded(child: title), const AppSheetCloseButton()],
    );

Widget appSheetHandleWithClose(Widget handle) => SizedBox(
      height: SizeConfig.ui(44),
      child: Stack(
        alignment: Alignment.center,
        children: [
          handle,
          const Align(
              alignment: Alignment.centerRight, child: AppSheetCloseButton()),
        ],
      ),
    );
