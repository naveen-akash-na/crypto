import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../colors/appColors.dart';
import '../displaySize/size.dart';
import '../models/chartModel.dart';
import '../utils/appStrings.dart';

class PriceChartWidget extends StatelessWidget {
  const PriceChartWidget({super.key, required this.chart});
  final PriceChart chart;

  @override
  Widget build(BuildContext context) {
    SizeConfig.bind(context);
    final values = chart.points;
    if (values.length < 2) {
      return Center(child: Text(AppStrings.text('chart.noHistoricalPrices')));
    }
    final first = values.first.price;
    final last = values.last.price;
    final color = last >= first ? Appcolors.positive : Appcolors.negative;
    final low = values
        .map((point) => point.price)
        .reduce((a, b) => a < b ? a : b);
    final high = values
        .map((point) => point.price)
        .reduce((a, b) => a > b ? a : b);
    final span = high - low;
    return LineChart(
      LineChartData(
        minY: low - (span == 0 ? low.abs() * .01 : span * .08),
        maxY: high + (span == 0 ? high.abs() * .01 : span * .08),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: span == 0 ? null : span / 3,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: Appcolors.borderFor(context), strokeWidth: 1),
        ),
        titlesData: const FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          touchSpotThreshold: SizeConfig.ui(18),
          getTouchedSpotIndicator: (bar, indexes) => indexes
              .map(
                (_) => TouchedSpotIndicatorData(
                  FlLine(color: color, strokeWidth: 1, dashArray: [4, 4]),
                  FlDotData(
                    show: true,
                    getDotPainter: (spot, percent, barData, index) =>
                        FlDotCirclePainter(
                          radius: SizeConfig.ui(4),
                          color: color,
                          strokeWidth: 2,
                          strokeColor: Colors.white,
                        ),
                  ),
                ),
              )
              .toList(),
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => Appcolors.primaryTextFor(context),
            getTooltipItems: (spots) => spots.map((spot) {
              final index = spot.x.round().clamp(0, values.length - 1);
              final point = values[index];
              final date =
                  '${point.time.day}/${point.time.month} ${point.time.hour.toString().padLeft(2, '0')}:${point.time.minute.toString().padLeft(2, '0')}';
              return LineTooltipItem(
                '\$${spot.y.toStringAsFixed(2)}\n$date',
                TextStyle(
                  color: Colors.white,
                  fontSize: SizeConfig.font(11),
                ),
              );
            }).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: values
                .asMap()
                .entries
                .map((entry) => FlSpot(entry.key.toDouble(), entry.value.price))
                .toList(),
            isCurved: true,
            color: color,
            barWidth: SizeConfig.ui(2.6),
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: color.withValues(alpha: .08),
            ),
          ),
        ],
      ),
    );
  }
}
