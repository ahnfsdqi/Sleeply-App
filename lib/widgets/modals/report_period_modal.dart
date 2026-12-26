import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/report_provider.dart';
import '../../theme/sleeply_decorations.dart';
import '../../theme/sleeply_theme.dart';
import '../../utils/date_formatters.dart';
import '../sleeply_button.dart';
import '../sleeply_toast.dart';

Future<void> showReportPeriodModal(BuildContext context) async {
  final reportProv = context.read<ReportProvider>();
  var tempPreset = reportProv.preset;
  DateTime? tempStart = reportProv.startDate;
  DateTime? tempEnd = reportProv.endDate;
  var calYear = tempEnd.year;
  var calMonth = tempEnd.month;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final firstOfMonth = DateTime(calYear, calMonth, 1);
        final offset = firstOfMonth.weekday - 1;
        final daysInMonth = DateTime(calYear, calMonth + 1, 0).day;
        final startMs = tempStart != null
            ? DateFormatters.startOfDay(tempStart!).millisecondsSinceEpoch
            : null;
        final endMs = tempEnd != null
            ? DateFormatters.startOfDay(tempEnd!).millisecondsSinceEpoch
            : startMs;

        void pickPreset(ReportPeriodPreset preset) {
          final range = reportProv.presetRange(preset);
          setModalState(() {
            tempPreset = preset;
            tempStart = range.$1;
            tempEnd = range.$2;
            calYear = range.$2.year;
            calMonth = range.$2.month;
          });
        }

        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.9,
          ),
          decoration: BoxDecoration(
            color: SleeplyDecorations.cardSurface(ctx),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border.all(
              color: SleeplyDecorations.borderColor(ctx),
              width: 1.5,
            ),
          ),
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: SleeplyColors.accentYellow,
                        shape: BoxShape.circle,
                        border: Border.all(color: SleeplyColors.ink, width: 1.5),
                      ),
                      child: const Icon(
                        LucideIcons.calendarRange,
                        size: 16,
                        color: SleeplyColors.ink,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Periode Statistik',
                        style: Theme.of(ctx)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontSize: 18),
                      ),
                    ),
                    SleeplyIconCircleButton(
                      icon: LucideIcons.x,
                      semanticLabel: 'Tutup',
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _PresetButton(
                      label: 'Hari',
                      active: tempPreset == ReportPeriodPreset.day,
                      onTap: () => pickPreset(ReportPeriodPreset.day),
                    ),
                    const SizedBox(width: 6),
                    _PresetButton(
                      label: 'Pekan',
                      active: tempPreset == ReportPeriodPreset.week,
                      onTap: () => pickPreset(ReportPeriodPreset.week),
                    ),
                    const SizedBox(width: 6),
                    _PresetButton(
                      label: 'Bulan',
                      active: tempPreset == ReportPeriodPreset.month,
                      onTap: () => pickPreset(ReportPeriodPreset.month),
                    ),
                    const SizedBox(width: 6),
                    _PresetButton(
                      label: 'Tahun',
                      active: tempPreset == ReportPeriodPreset.year,
                      onTap: () => pickPreset(ReportPeriodPreset.year),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: _PresetChip(
                        label: 'Sepanjang waktu',
                        active: tempPreset == ReportPeriodPreset.all,
                        onTap: () => pickPreset(ReportPeriodPreset.all),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 7,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: SleeplyDecorations.softCreamSurface(ctx),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: SleeplyDecorations.borderColor(ctx)
                                .withValues(alpha: 0.25),
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(LucideIcons.calendar, size: 13),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                '${DateFormatters.formatDotDate(tempStart ?? DateTime.now())} - ${DateFormatters.formatDotDate(tempEnd ?? tempStart ?? DateTime.now())}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: SleeplyDecorations.softCreamSurface(ctx),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: SleeplyDecorations.borderColor(ctx),
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          SleeplyIconCircleButton(
                            icon: LucideIcons.chevronLeft,
                            semanticLabel: 'Bulan sebelumnya',
                            backgroundColor:
                                SleeplyDecorations.cardSurface(ctx),
                            onPressed: () {
                              final prev = DateTime(calYear, calMonth - 1, 1);
                              setModalState(() {
                                calYear = prev.year;
                                calMonth = prev.month;
                              });
                            },
                          ),
                          Text(
                            DateFormatters.formatMonthYear(firstOfMonth),
                            style: Theme.of(ctx)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontSize: 14),
                          ),
                          SleeplyIconCircleButton(
                            icon: LucideIcons.chevronRight,
                            semanticLabel: 'Bulan berikutnya',
                            backgroundColor:
                                SleeplyDecorations.cardSurface(ctx),
                            onPressed: () {
                              final next = DateTime(calYear, calMonth + 1, 1);
                              setModalState(() {
                                calYear = next.year;
                                calMonth = next.month;
                              });
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: const ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min']
                            .map(
                              (d) => Expanded(
                                child: Center(
                                  child: Text(
                                    d,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 6),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: offset + daysInMonth,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisSpacing: 4,
                          crossAxisSpacing: 2,
                        ),
                        itemBuilder: (_, idx) {
                          if (idx < offset) return const SizedBox.shrink();
                          final day = idx - offset + 1;
                          final cur = DateTime(calYear, calMonth, day);
                          final curMs = cur.millisecondsSinceEpoch;
                          final isStart = startMs != null && curMs == startMs;
                          final isEnd = endMs != null && curMs == endMs;
                          final inRange = startMs != null &&
                              endMs != null &&
                              curMs > startMs &&
                              curMs < endMs;

                          return InkWell(
                            onTap: () {
                              setModalState(() {
                                tempPreset = ReportPeriodPreset.custom;
                                if (tempStart == null ||
                                    (tempStart != null && tempEnd != null)) {
                                  tempStart = cur;
                                  tempEnd = null;
                                } else {
                                  if (cur.isBefore(tempStart!)) {
                                    tempEnd = tempStart;
                                    tempStart = cur;
                                  } else {
                                    tempEnd = cur;
                                  }
                                }
                              });
                            },
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: (isStart || isEnd)
                                    ? SleeplyColors.accentYellow
                                    : (inRange
                                        ? SleeplyColors.accentYellow
                                            .withValues(alpha: 0.35)
                                        : Colors.transparent),
                                borderRadius: BorderRadius.circular(
                                  (isStart || isEnd) ? 999 : 8,
                                ),
                                border: (isStart || isEnd)
                                    ? Border.all(
                                        color: SleeplyColors.ink,
                                        width: 1.5,
                                      )
                                    : null,
                              ),
                              child: Text(
                                '$day',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: (isStart || isEnd || inRange)
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: (isStart || isEnd)
                                      ? SleeplyColors.ink
                                      : SleeplyDecorations.inkColor(ctx),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: SleeplyPillButton(
                        label: 'Reset',
                        backgroundColor: SleeplyDecorations.cardSurface(ctx),
                        foregroundColor: SleeplyDecorations.inkColor(ctx),
                        onPressed: () {
                          reportProv.resetToWeek();
                          Navigator.of(ctx).pop();
                          showSleeplyToast(
                            context,
                            'Periode direset ke Pekan (7 Hari)',
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SleeplyPillButton(
                        label: 'Terapkan',
                        withHardShadow: true,
                        onPressed: () {
                          final s = tempStart ?? DateTime.now();
                          final e = tempEnd ?? s;
                          reportProv.applyPeriod(tempPreset, s, e);
                          Navigator.of(ctx).pop();
                          showSleeplyToast(
                            context,
                            'Periode diterapkan: ${DateFormatters.formatDotDate(s)} - ${DateFormatters.formatDotDate(e)}',
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _PresetButton extends StatelessWidget {
  const _PresetButton({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: _PresetChip(label: label, active: active, onTap: onTap),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active
              ? SleeplyColors.accentYellow
              : SleeplyDecorations.cardSurface(context),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? SleeplyColors.ink
                : SleeplyDecorations.borderColor(context).withValues(alpha: 0.3),
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: active ? FontWeight.w800 : FontWeight.w700,
            color: active
                ? SleeplyColors.ink
                : SleeplyDecorations.mutedColor(context),
          ),
        ),
      ),
    );
  }
}
