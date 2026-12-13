import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import '../../controllers/watchlistController.dart';
import '../../displaySize/size.dart';
import '../../widgets/coinTile.dart';
import '../../widgets/emptyWidget.dart';
import '../../widgets/errorWidget.dart';
import '../../widgets/loadingWidget.dart';
import '../../widgets/offlineStatus.dart';
import '../coinDetails/coinDetailScreen.dart';
import '../../utils/appStrings.dart';

class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({super.key});
  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    final controller = Get.find<WatchlistController>();
    return Obx(() {
      if (controller.loading.value && controller.coins.isEmpty) {
        return const LoadingWidget();
      }
      if (controller.error.value.isNotEmpty && controller.coins.isEmpty) {
        return AppErrorWidget(
          message: controller.error.value,
          onRetry: controller.refreshCoins,
        );
      }
      if (controller.ids.isEmpty) {
        return EmptyWidget(message: AppStrings.text('watchlist.empty'));
      }
      if (controller.coins.isEmpty) {
        return LoadingWidget(
          label: AppStrings.text('common.loadingSavedCoins'),
        );
      }
      return Column(
        children: [
          // OfflineStatus(isOffline: controller.serverOffline),
          Expanded(
            child: RefreshIndicator(
              onRefresh: controller.refreshCoins,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: controller.coins.length,
                separatorBuilder: (_, _) => const SizedBox.shrink(),
                itemBuilder: (context, index) {
                  final coin = controller.coins[index];
                  return CoinTile(
                    coin: coin,
                    isSaved: true,
                    onWatch: () => controller.toggle(coin.id),
                    onTap: () => Get.to(() => CoinDetailScreen(coin: coin)),
                  );
                },
              ),
            ),
          ),
        ],
      );
    });
  }
}
