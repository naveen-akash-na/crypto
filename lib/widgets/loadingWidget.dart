import 'package:material_ui/material_ui.dart';

import '../colors/appColors.dart';
import '../displaySize/size.dart';
import '../utils/appStrings.dart';

class LoadingWidget extends StatelessWidget {
  const LoadingWidget({super.key, this.label});
  final String? label;
  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    return Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(color: Appcolors.appTheme),
        SizedBox(height: SizeConfig.spacing(14)),
        Text(
          label ?? AppStrings.text('common.loadingMarketData'),
          style: TextStyle(color: Appcolors.secondaryTextFor(context)),
        ),
      ],
    ),
    );
  }
}
