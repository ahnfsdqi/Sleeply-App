import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/report_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';
import '../utils/date_formatters.dart';
import '../widgets/modals/report_period_modal.dart';
import '../widgets/report_bar_chart.dart';
import '../widgets/sleeply_button.dart';
import '../widgets/sleeply_card.dart';
import '../widgets/state_placeholders.dart';

class ReportScreen extends StatelessWidget {
  const ReportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final reportProv = context.watch<ReportProvider>();
    final settings = context.watch<SettingsProvider>().settings;
    final uid = context.read<AuthProvider>().user?.uid ?? 'local-user';
    final goal = settings.sleepGoal;
    final goalLabel = DateFormatters.formatGoalHours(goal);

    final records = reportProv.periodRecordsChronological;
    final summary = reportProv.summaryForPeriod(goal);
    final hasData = summary.totalDays > 0 && records.isNotEmpty;
    final (totalLabel, chartTitle) = reportProv.periodMeta;
    final selectedIdx = reportProv.selectedBarIndex;
    final selectedRecord =
        (selectedIdx != null && selectedIdx >= 0 && selectedIdx < records.length)
            ? records[selectedIdx]
            : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Laporan Tidur',
                style: Theme.of(context)
                    .textTheme
                    .headlineMedium
                    ?.copyWith(fontSize: 24),
              ),
            ),
            SleeplyIconCircleButton(
              icon: LucideIcons.slidersHorizontal,
              semanticLabel: 'Filter Periode Statistik',
              backgroundColor: SleeplyColors.accentPurple.withValues(alpha: 0.16),
              withHardShadow: true,
              onPressed: () => showReportPeriodModal(context),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Pantau konsistensi durasi dan jadwal tidurmu dari waktu ke waktu.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12),
        ),
        const SizedBox(height: 14),
        if (reportProv.isLoading)
          const SleeplyLoadingState(message: 'Menyusun statistik tidur...')
        else if (reportProv.errorMessage != null)
          SleeplyErrorState(
            title: 'Gagal Memuat Laporan',
            message: reportProv.errorMessage!,
            onRetry: () => reportProv.loadReportData(uid),
          )
        else ...[
          Row(
            children: [
              Expanded(
                child: SleeplyCard(
                  roundedUniform: true,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? SleeplyColors.nightCardAlt
                      : SleeplyColors.softBlueSurface,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: SleeplyColors.accentBlue,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: SleeplyColors.ink,
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              LucideIcons.trendingUp,
                              size: 15,
                              color: SleeplyColors.ink,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'TIDUR TERLAMA',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        hasData && summary.longestRecord != null
                            ? DateFormatters.formatHoursAsHM(
                                summary.longestRecord!.durationHours,
                              )
                            : '-',
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                              fontSize: 22,
                              color: SleeplyColors.accentBlue,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        summary.longestRecord?.dateLabel ?? 'Belum ada data',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SleeplyCard(
                  roundedUniform: true,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? SleeplyColors.nightCardAlt
                      : SleeplyColors.softPurpleSurface,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: SleeplyColors.accentPurple,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: SleeplyColors.ink,
                                width: 1.5,
                              ),
                            ),
                            child: const Icon(
                              LucideIcons.trendingDown,
                              size: 15,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'TIDUR TERSINGKAT',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        hasData && summary.shortestRecord != null
                            ? DateFormatters.formatHoursAsHM(
                                summary.shortestRecord!.durationHours,
                              )
                            : '-',
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                              fontSize: 22,
                              color: SleeplyColors.deepPurple,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        summary.shortestRecord?.dateLabel ?? 'Belum ada data',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SleeplyCard(
            roundedUniform: true,
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
            child: Row(
              children: [
                Expanded(
                  child: _StatColumn(
                    label: 'Rata-Rata',
                    value: hasData
                        ? DateFormatters.formatHoursAsHM(summary.averageHours)
                        : '-',
                    valueColor: SleeplyColors.accentBlue,
                  ),
                ),
                Expanded(
                  child: _StatColumn(
                    label: totalLabel,
                    value: hasData
                        ? DateFormatters.formatHoursAsHM(summary.totalHours)
                        : '-',
                    valueColor: SleeplyColors.deepPurple,
                  ),
                ),
                Expanded(
                  child: _StatColumn(
                    label: 'Capai Target',
                    value: hasData
                        ? '${summary.targetDays} / ${summary.totalDays} Hari'
                        : '-',
                    valueColor: SleeplyColors.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SleeplyCard(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        chartTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontSize: 14.5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: SleeplyDecorations.softCreamSurface(context),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: SleeplyDecorations.borderColor(context)
                              .withValues(alpha: 0.2),
                        ),
                      ),
                      child: Text(
                        'Target $goalLabel',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ReportBarChart(
                  records: records,
                  sleepGoal: goal,
                  selectedIndex: selectedIdx,
                  onSelectBar: reportProv.selectBar,
                ),
                const SizedBox(height: 12),
                DashedBorderBox(
                  borderRadius:
                      selectedRecord?.isMultiSession == true ? 18 : 999,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              selectedRecord != null
                                  ? (selectedRecord.isMultiSession
                                      ? selectedRecord.dateLabel
                                      : '${selectedRecord.dateLabel} (${selectedRecord.bedtime} - ${selectedRecord.waketime})')
                                  : (records.isEmpty
                                      ? 'Tidak ada data tidur pada periode ini'
                                      : 'Ketuk batang grafik untuk detail sesi tidur'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            selectedRecord != null
                                ? selectedRecord.dailyDurationLabel
                                : (hasData ? '--' : '-'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: selectedRecord != null
                                  ? SleeplyColors.primary
                                  : SleeplyDecorations.mutedColor(context),
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (selectedRecord != null &&
                          selectedRecord.isMultiSession) ...[
                        const SizedBox(height: 4),
                        Text(
                          selectedRecord.primarySessionRangeLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: SleeplyDecorations.mutedColor(context),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(fontSize: 11, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: valueColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
        ),
      ],
    );
  }
}
