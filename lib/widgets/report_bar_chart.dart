import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../models/sleep_record.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';
import '../utils/date_formatters.dart';
import '../utils/sleep_validators.dart';

/// Grafik batang interaktif fl_chart dengan garis target putus-putus dan scroll horizontal (>7 data).
class ReportBarChart extends StatelessWidget {
  const ReportBarChart({
    super.key,
    required this.records,
    required this.sleepGoal,
    required this.selectedIndex,
    required this.onSelectBar,
  });

  final List<SleepRecord> records;
  final double sleepGoal;
  final int? selectedIndex;
  final ValueChanged<int?> onSelectBar;

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) {
      return Container(
        height: 220,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(
          'Belum ada catatan tidur pada periode yang dipilih.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
        ),
      );
    }

    final maxRecordHours = records.fold<double>(
      0,
      (prev, r) => max(prev, r.durationHours),
    );
    final maxY = max(10.0, max(sleepGoal, maxRecordHours).ceilToDouble() + 1.0);
    final isScrollable = records.length > 7;
    final border = SleeplyDecorations.borderColor(context);
    final muted = SleeplyDecorations.mutedColor(context);
    final goalShort = DateFormatters.formatGoalShort(sleepGoal);

    final chartWidget = BarChart(
      BarChartData(
        maxY: maxY,
        minY: 0,
        alignment: BarChartAlignment.spaceAround,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(
          show: true,
          border: Border(
            bottom: BorderSide(color: border, width: 1.5),
          ),
        ),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            HorizontalLine(
              y: sleepGoal,
              color: SleeplyColors.primary,
              strokeWidth: 2,
              dashArray: [6, 4],
              label: HorizontalLineLabel(
                show: true,
                alignment: Alignment.topRight,
                padding: const EdgeInsets.only(right: 2, bottom: 2),
                style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: SleeplyColors.primary,
                ),
                labelResolver: (_) => 'Target $goalShort',
              ),
            ),
          ],
        ),
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => SleeplyColors.ink,
            tooltipPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            maxContentWidth: 220,
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final rec = records[group.x];
              final durationLine = rec.isMultiSession
                  ? rec.dailyDurationLabel
                  : DateFormatters.formatBarDuration(rec.durationHours);
              return BarTooltipItem(
                '$durationLine\n${rec.primarySessionRangeLabel}',
                const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              );
            },
          ),
          touchCallback: (event, response) {
            if (!event.isInterestedForInteractions ||
                response == null ||
                response.spot == null) {
              return;
            }
            if (event is FlTapUpEvent) {
              final tappedIdx = response.spot!.touchedBarGroupIndex;
              onSelectBar(tappedIdx == selectedIndex ? null : tappedIdx);
            }
          },
        ),
        titlesData: FlTitlesData(
          topTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              getTitlesWidget: (value, meta) {
                final idx = value.toInt();
                if (idx < 0 || idx >= records.length) {
                  return const SizedBox.shrink();
                }
                return SideTitleWidget(
                  meta: meta,
                  space: 4,
                  child: Text(
                    DateFormatters.formatBarDuration(records[idx].durationHours),
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: SleeplyDecorations.inkColor(context),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                );
              },
            ),
          ),
          leftTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) {
                final idx = value.toInt();
                if (idx < 0 || idx >= records.length) {
                  return const SizedBox.shrink();
                }
                final rec = records[idx];
                final dObj = SleepValidators.getEffectiveSleepDate(
                  DateTime.fromMillisecondsSinceEpoch(rec.timestamp),
                );
                final label = isScrollable
                    ? DateFormatters.formatDayMonthShort(dObj)
                    : rec.shortDay.substring(0, min(3, rec.shortDay.length));
                return SideTitleWidget(
                  meta: meta,
                  space: 6,
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: idx == selectedIndex
                          ? SleeplyDecorations.inkColor(context)
                          : muted,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: List.generate(records.length, (idx) {
          final rec = records[idx];
          final hit =
              !rec.cancelled && rec.targetEligibleHours >= sleepGoal;
          final selected = idx == selectedIndex;
          final barColor = rec.cancelled
              ? SleeplyColors.primary
              : (hit ? SleeplyColors.accentBlue : SleeplyColors.accentPurple);
          return BarChartGroupData(
            x: idx,
            barRods: [
              BarChartRodData(
                toY: rec.durationHours.clamp(0.0, maxY),
                width: 24,
                color: barColor,
                // Ujung batang siku (tanpa radius) dengan garis tepi hitam
                // tegas bergaya neo-brutalism.
                borderRadius: BorderRadius.zero,
                borderSide: BorderSide(
                  color: selected ? SleeplyColors.accentYellow : border,
                  width: selected ? 2.5 : 1.5,
                ),
              ),
            ],
          );
        }),
      ),
    );

    if (isScrollable) {
      return SizedBox(
        height: 240,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: max(320, records.length * 56.0),
            child: chartWidget,
          ),
        ),
      );
    }

    return SizedBox(
      height: 240,
      child: chartWidget,
    );
  }
}
