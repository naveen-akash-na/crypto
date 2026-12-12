import 'package:material_ui/material_ui.dart';

import '../colors/appColors.dart';
import '../displaySize/size.dart';
import '../utils/appStrings.dart';

class EmptyWidget extends StatelessWidget {
  const EmptyWidget({super.key, this.message});
  final String? message;
  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    return Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.search_off_rounded,
          size: SizeConfig.icon(42),
          color: Appcolors.secondaryTextFor(context),
        ),
        SizedBox(height: SizeConfig.spacing(10)),
        Text(
          message ?? AppStrings.text('common.empty'),
          style: TextStyle(color: Appcolors.secondaryTextFor(context)),
        ),
      ],
    ),
    );
  }
}
