import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../colors/appColors.dart';

class SparklineChart extends StatelessWidget {
  const SparklineChart({
    super.key,
    required this.values,
    required this.positive,
  });
  final List<double> values;
  final bool positive;
  @override
  Widget build(BuildContext context) {
    if (values.length < 2) return const SizedBox(width: 72, height: 30);
    final low = values.reduce((a, b) => a < b ? a : b),
        high = values.reduce((a, b) => a > b ? a : b);
    final span = high - low;
    return SizedBox(
      width: 72,
      height: 32,
      child: LineChart(
        LineChartData(
          minY: low - span * .1,
          maxY: high + span * .1,
          gridData: const FlGridData(show: false),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          lineTouchData: const LineTouchData(enabled: false),
          lineBarsData: [
            LineChartBarData(
              spots: values
                  .asMap()
                  .entries
                  .map((entry) => FlSpot(entry.key.toDouble(), entry.value))
                  .toList(),
              isCurved: true,
              barWidth: 1.8,
              dotData: const FlDotData(show: false),
              color: positive ? Appcolors.positive : Appcolors.negative,
            ),
          ],
        ),
      ),
    );
  }
}
