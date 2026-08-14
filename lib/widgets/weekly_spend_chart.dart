// lib/widgets/weekly_spend_chart.dart

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/models/transaction_model.dart';

class WeeklySpendChart extends StatelessWidget {
  final List<TransactionModel> transactions;

  const WeeklySpendChart({super.key, required this.transactions});

  @override
  Widget build(BuildContext context) {
    // Calculate last 7 days spend per day
    final now = DateTime.now();
    final dayLabels = <String>[];
    final dayTotals = List<double>.filled(7, 0.0);

    for (int i = 6; i >= 0; i--) {
      final date = now.subtract(Duration(days: i));
      final label = i == 0 ? 'Today' : _weekdayAbbr(date.weekday);
      dayLabels.add(label);

      double sum = 0.0;
      for (final tx in transactions) {
        if (tx.isDebit &&
            tx.date.year == date.year &&
            tx.date.month == date.month &&
            tx.date.day == date.day) {
          sum += tx.amount;
        }
      }
      dayTotals[6 - i] = sum;
    }

    double maxVal = dayTotals.reduce((a, b) => a > b ? a : b);
    if (maxVal == 0) maxVal = 100.0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Weekly Spend Trend',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Daily breakdown (Last 7 Days)',
                    style: TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Max: ₹${NumberFormat('#,##,###').format(maxVal.round())}',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          SizedBox(
            height: 124,
            child: BarChart(
              BarChartData(
                alignment: BarChartAlignment.spaceAround,
                maxY: maxVal * 1.15,
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => const Color(0xFF0F172A),
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      return BarTooltipItem(
                        '₹${NumberFormat('#,##,###').format(rod.toY.round())}',
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  show: true,
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final idx = value.toInt();
                        if (idx >= 0 && idx < dayLabels.length) {
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              dayLabels[idx],
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: idx == 6 ? FontWeight.w800 : FontWeight.w500,
                                color: idx == 6 ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                              ),
                            ),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
                ),
                gridData: const FlGridData(show: false),
                borderData: FlBorderData(show: false),
                barGroups: List.generate(7, (idx) {
                  final isToday = idx == 6;
                  return BarChartGroupData(
                    x: idx,
                    barRods: [
                      BarChartRodData(
                        toY: dayTotals[idx],
                        color: isToday ? const Color(0xFF0F172A) : const Color(0xFF94A3B8),
                        width: 18,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ],
                  );
                }),
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _weekdayAbbr(int day) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return names[day - 1];
  }
}
