import 'package:material_ui/material_ui.dart';

import '../utils/appStrings.dart';

import '../colors/appColors.dart';
import '../displaySize/size.dart';

class AppErrorWidget extends StatelessWidget {
  const AppErrorWidget({
    super.key,
    required this.message,
    required this.onRetry,
  });
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    return Center(
    child: Padding(
      padding: EdgeInsets.all(SizeConfig.spacing(28)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Icon(
          //   Icons.cloud_off_outlined,
          //   size: SizeConfig.icon(42),
          //   color: Appcolors.secondaryTextFor(context),
          // ),
          // SizedBox(height: SizeConfig.spacing(12)),
          Text(message, textAlign: TextAlign.center, style: TextStyle(color: Appcolors.primaryText),),
          SizedBox(height: SizeConfig.spacing(12)),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, color: Appcolors.primaryText,),
            label: Text(AppStrings.text('common.retry'), style: TextStyle(color: Appcolors.primaryText),),
          ),
        ],
      ),
    ),
    );
  }
}
