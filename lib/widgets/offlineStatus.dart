import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';

import '../colors/appColors.dart';
import '../displaySize/size.dart';
import '../utils/appStrings.dart';

class OfflineStatus extends StatelessWidget {
  const OfflineStatus({super.key, required this.isOffline});

  final RxBool isOffline;

  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    return Obx(() {
      if (!isOffline.value) return const SizedBox.shrink();
      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: SizeConfig.spacing(14),
          vertical: SizeConfig.spacing(4),
        ),
        child: Row(
          children: [
            Icon(
              Icons.cloud_off_outlined,
              size: SizeConfig.icon(15),
              color: Appcolors.appTheme,
            ),
            SizedBox(width: SizeConfig.spacing(6)),
            Expanded(
              child: Text(
                AppStrings.text('common.serverUnavailable'),
                style: TextStyle(
                  fontSize: SizeConfig.font(11),
                  color: Appcolors.secondaryTextFor(context),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}