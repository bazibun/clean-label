import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../theme.dart';

class RiskDonut extends StatelessWidget {
  const RiskDonut({
    super.key,
    required this.byRisk,
    required this.total,
    this.size = 132,
  });

  final Map<int, int> byRisk;
  final int total;
  final double size;

  @override
  Widget build(BuildContext context) {
    final List<int> levels = <int>[
      0,
      1,
      2,
      3,
      4,
    ].where((int level) => (byRisk[level] ?? 0) > 0).toList(growable: false);

    if (total == 0 || levels.isEmpty) {
      return SizedBox(
        width: size,
        height: size,
        child: const Center(
          child: Text(
            'Добавок\nнет',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.inkFaint, fontSize: 12),
          ),
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          PieChart(
            PieChartData(
              startDegreeOffset: -90,
              sectionsSpace: 3,
              centerSpaceRadius: size * 0.31,
              sections: levels
                  .map(
                    (int level) => PieChartSectionData(
                      value: (byRisk[level] ?? 0).toDouble(),
                      color: riskColor(level),
                      radius: size * 0.15,
                      showTitle: false,
                    ),
                  )
                  .toList(growable: false),
            ),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                '$total',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'добавок',
                style: TextStyle(fontSize: 10.5, color: AppColors.inkSoft),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class RiskLegend extends StatelessWidget {
  const RiskLegend({super.key, required this.byRisk});

  final Map<int, int> byRisk;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: List<Widget>.generate(5, (int level) {
        final int count = byRisk[level] ?? 0;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3.5),
          child: Row(
            children: <Widget>[
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: count == 0 ? AppColors.line : riskColor(level),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  kRiskLabels[level],
                  style: TextStyle(
                    fontSize: 12.5,
                    color: count == 0 ? AppColors.inkFaint : AppColors.ink,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Text(
                '$count',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: count == 0 ? AppColors.inkFaint : AppColors.ink,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
