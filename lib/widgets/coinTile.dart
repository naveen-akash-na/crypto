import 'package:material_ui/material_ui.dart';

import '../colors/appColors.dart';
import '../displaySize/size.dart';
import '../models/coinModel.dart';
import '../utils/numberFormatter.dart';
import '../utils/appStrings.dart';
import 'sparklineChart.dart';

class CoinTile extends StatelessWidget {
  const CoinTile({
    super.key,
    required this.coin,
    required this.isSaved,
    required this.onWatch,
    required this.onTap,
  });
  final Coin coin;
  final bool isSaved;
  final VoidCallback onWatch;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    final compact = MediaQuery.sizeOf(context).width < 380;
    final color = coin.change24h >= 0 ? Appcolors.positive : Appcolors.negative;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: SizeConfig.spacing(10),
          vertical: SizeConfig.spacing(10),
        ),
        child: Row(
          children: [
            if (coin.image.isEmpty)
              CircleAvatar(
                radius: SizeConfig.icon(20),
                child: Text(coin.symbol.isEmpty ? '?' : coin.symbol[0]),
              )
            else
              ClipOval(
                child: Image.network(
                  coin.image,
                  width: SizeConfig.icon(40),
                  height: SizeConfig.icon(40),
                  errorBuilder: (_, _, _) => CircleAvatar(
                    radius: SizeConfig.icon(20),
                    child: Text(coin.symbol.isEmpty ? '?' : coin.symbol[0]),
                  ),
                ),
              ),
            SizedBox(width: SizeConfig.spacing(11)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    coin.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Appcolors.primaryTextFor(context),
                      fontSize: SizeConfig.font(15),
                    ),
                  ),
                  SizedBox(height: SizeConfig.spacing(3)),
                  Text(
                    '${coin.symbol}  ·  ${coin.rank == null ? '—' : '#${coin.rank}'}',
                    style: TextStyle(
                      color: Appcolors.secondaryTextFor(context),
                      fontSize: SizeConfig.font(12),
                    ),
                  ),
                ],
              ),
            ),
            if (!compact)
              SparklineChart(
                values: coin.sparkline,
                positive: coin.change24h >= 0,
              ),
            SizedBox(width: SizeConfig.spacing(compact ? 6 : 10)),
            SizedBox(
              width: SizeConfig.ui(compact ? 82 : 98),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    priceText(coin.price),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: SizeConfig.font(13),
                      color: Appcolors.primaryTextFor(context),
                    ),
                  ),
                  Text(
                    percentText(coin.change24h),
                    style: TextStyle(
                      color: color,
                      fontSize: SizeConfig.font(12),
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              alignment: Alignment.centerRight,
              constraints: BoxConstraints(
                minWidth: SizeConfig.ui(30),
              ),
              padding: EdgeInsets.zero,
              tooltip: AppStrings.text(
                isSaved ? 'watchlist.remove' : 'watchlist.add',
              ),
              onPressed: onWatch,
              icon: Icon(
                isSaved ? Icons.bookmark : Icons.bookmark_border,
                color: isSaved
                    ? Appcolors.appTheme
                    : Appcolors.secondaryTextFor(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
