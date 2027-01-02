import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../providers/history_provider.dart';
import '../providers/report_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/sleep_session_provider.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';
import '../utils/date_formatters.dart';
import '../widgets/sleeply_button.dart';
import '../widgets/sleeply_card.dart';
import '../widgets/sleeply_mascot.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.onNavigateTab,
  });

  final ValueChanged<int> onNavigateTab;

  @override
  Widget build(BuildContext context) {
    final schedProv = context.watch<ScheduleProvider>();
    final histProv = context.watch<HistoryProvider>();
    final reportProv = context.watch<ReportProvider>();
    final settings = context.watch<SettingsProvider>().settings;
    final sessionProv = context.watch<SleepSessionProvider>();

    final activeSched = schedProv.activeSchedule;
    final goal = settings.sleepGoal;
    final goalLabel = DateFormatters.formatGoalHours(goal);
    final recent3 = histProv.records.take(3).toList();
    final summary7 = reportProv.summaryLast7Days(goal);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      children: [
        SleeplyAccentFrame(
          frameColor: SleeplyColors.accentPurple,
          child: SleeplyInnerCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: SleeplyColors.accentPurple
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                    radius: 3,
                                    backgroundColor: SleeplyColors.deepPurple,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'JADWAL AKTIF',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: SleeplyColors.deepPurple,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              activeSched?.label ?? 'Tidak Ada Jadwal Aktif',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontSize: 18),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: SleeplyColors.accentYellow,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: SleeplyColors.ink,
                            width: 1.5,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: SleeplyColors.shadowInk,
                              offset: Offset(2, 2),
                              blurRadius: 0,
                            ),
                          ],
                        ),
                        child: const Center(
                          child: SleeplyMascot(size: 34, eyesOnly: true),
                        ),
                      ),
                    ],
                  ),
                ),
                const DashedDivider(),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activeSched != null
                            ? '${activeSched.bedtime} - ${activeSched.waketime}'
                            : '00:00 - 00:00',
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                              fontSize: 28,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        activeSched != null
                            ? activeSched.days.join(', ')
                            : 'Aktifkan jadwal di menu Jadwal Tidur',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      if (activeSched != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Aktif berikutnya: '
                          '${activeSched.nextActivationLabel(DateTime.now())}',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: SleeplyColors.deepPurple,
                              ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: SleeplyColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: SleeplyColors.primary,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              LucideIcons.timer,
                              size: 14,
                              color: SleeplyColors.ink,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                sessionProv.countdownText(activeSched),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: SleeplyColors.ink,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: SleeplyPillButton(
                          label: 'Kelola Jadwal',
                          backgroundColor:
                              SleeplyDecorations.cardSurface(context),
                          foregroundColor:
                              SleeplyDecorations.inkColor(context),
                          minHeight: 44,
                          onPressed: () => onNavigateTab(1),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SleeplyCard(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'RINGKASAN RIWAYAT TIDUR',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Sesi Tidur Terbaru',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontSize: 17),
                        ),
                      ],
                    ),
                  ),
                  SleeplyPillButton(
                    label: 'Semua',
                    trailingIcon: LucideIcons.arrowRight,
                    minHeight: 36,
                    backgroundColor:
                        SleeplyDecorations.softCreamSurface(context),
                    foregroundColor: SleeplyDecorations.inkColor(context),
                    onPressed: () => onNavigateTab(2),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (recent3.isEmpty)
                Text(
                  'Belum ada sesi tidur tercatat.',
                  style: Theme.of(context).textTheme.bodySmall,
                )
              else
                ...List.generate(recent3.length, (i) {
                  final rec = recent3[i];
                  final hit = !rec.cancelled && rec.durationHours >= goal;
                  return Padding(
                    padding: EdgeInsets.only(bottom: i == recent3.length - 1 ? 0 : 10),
                    child: DashedBorderBox(
                      borderRadius: 999,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  rec.dateLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),
                                Text(
                                  '${rec.bedtime} - ${rec.waketime}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        fontSize: 11,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: hit
                                  ? SleeplyColors.accentYellow
                                  : SleeplyDecorations.cardSurface(context),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: SleeplyColors.ink,
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              rec.durationLabel,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: hit
                                    ? SleeplyColors.ink
                                    : SleeplyColors.purplePillFg,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SleeplyCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'RINGKASAN LAPORAN MINGGUAN',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Evaluasi 7 Hari Terakhir',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontSize: 17),
                              ),
                            ],
                          ),
                        ),
                        SleeplyPillButton(
                          label: 'Grafik',
                          trailingIcon: LucideIcons.arrowRight,
                          minHeight: 36,
                          backgroundColor:
                              SleeplyDecorations.softCreamSurface(context),
                          foregroundColor:
                              SleeplyDecorations.inkColor(context),
                          onPressed: () => onNavigateTab(3),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      decoration: BoxDecoration(
                        color: SleeplyDecorations.softCreamSurface(context),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: SleeplyDecorations.borderColor(context),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Column(
                                children: [
                                  Text(
                                    'Rata-rata 7 Hari',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    DateFormatters.formatHoursAsHM(
                                      summary7.averageHours,
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium
                                        ?.copyWith(
                                          fontSize: 22,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Container(
                            width: 1.5,
                            height: 46,
                            color: SleeplyDecorations.inkColor(context)
                                .withValues(alpha: 0.2),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Column(
                                children: [
                                  Text(
                                    'Total Mingguan',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    DateFormatters.formatHoursAsHM(
                                      summary7.totalHours,
                                    ),
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium
                                        ?.copyWith(
                                          fontSize: 22,
                                          color: SleeplyColors.deepPurple,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                decoration: BoxDecoration(
                  color: SleeplyColors.accentBlue.withValues(alpha: 0.16),
                  border: Border(
                    top: BorderSide(
                      color: SleeplyDecorations.borderColor(context),
                      width: 1.5,
                    ),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Pencapaian Target Tidur $goalLabel',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontSize: 12),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: SleeplyDecorations.cardSurface(context),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: SleeplyColors.ink,
                              width: 1.5,
                            ),
                          ),
                          child: Text(
                            '${summary7.targetDays} / ${summary7.totalDays == 0 ? 7 : summary7.totalDays} Hari',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Container(
                      height: 14,
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: SleeplyDecorations.cardSurface(context),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: SleeplyColors.ink, width: 1.5),
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FractionallySizedBox(
                          widthFactor: summary7.targetPercentage,
                          child: Container(
                            decoration: BoxDecoration(
                              color: SleeplyColors.primary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
