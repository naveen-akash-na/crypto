import 'package:material_ui/material_ui.dart';

import '../colors/appColors.dart';
import '../utils/appStrings.dart';

class EmptyWidget extends StatelessWidget {
  const EmptyWidget({super.key, this.message});
  final String? message;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.search_off_rounded,
          size: 42,
          color: Appcolors.secondaryTextFor(context),
        ),
        const SizedBox(height: 10),
        Text(
          message ?? AppStrings.text('common.empty'),
          style: TextStyle(color: Appcolors.secondaryTextFor(context)),
        ),
      ],
    ),
  );
}
