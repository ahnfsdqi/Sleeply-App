import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../models/sleep_record.dart';
import '../providers/auth_provider.dart';
import '../providers/history_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';
import '../utils/date_formatters.dart';
import '../widgets/sleeply_button.dart';
import '../widgets/sleeply_card.dart';
import '../widgets/sleeply_toast.dart';
import '../widgets/state_placeholders.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final histProv = context.watch<HistoryProvider>();
    final settings = context.watch<SettingsProvider>().settings;
    final uid = context.read<AuthProvider>().user?.uid ?? 'local-user';
    final goal = settings.sleepGoal;
    final goalShort = DateFormatters.formatGoalShort(goal);
    final filtered = histProv.filteredRecords(goal);

    final Map<String, List<SleepRecord>> grouped = {};
    for (final rec in filtered) {
      final groupLabel = DateFormatters.getTimeGroupLabel(
        histProv.effectiveDateOf(rec),
      );
      grouped.putIfAbsent(groupLabel, () => []).add(rec);
    }

    final topControls = <Widget>[
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Riwayat Tidur',
                  style: Theme.of(context)
                      .textTheme
                      .headlineMedium
                      ?.copyWith(fontSize: 24),
                ),
                const SizedBox(height: 2),
                Text(
                  'Menampilkan ${filtered.length} dari ${histProv.records.length} catatan tidur.',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: SleeplyDecorations.cardSurface(context),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: SleeplyDecorations.borderColor(context),
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ViewModeIcon(
                  icon: LucideIcons.list,
                  label: 'Tampilan Daftar',
                  active: histProv.viewMode == HistoryViewMode.list,
                  onTap: () => histProv.setViewMode(HistoryViewMode.list),
                ),
                _ViewModeIcon(
                  icon: LucideIcons.layoutGrid,
                  label: 'Tampilan Kisi',
                  active: histProv.viewMode == HistoryViewMode.grid,
                  onTap: () => histProv.setViewMode(HistoryViewMode.grid),
                ),
                _ViewModeIcon(
                  icon: LucideIcons.rows3,
                  label: 'Tampilan Ubin',
                  active: histProv.viewMode == HistoryViewMode.tile,
                  onTap: () => histProv.setViewMode(HistoryViewMode.tile),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Container(
        decoration: SleeplyDecorations.hardShadowCard(
          context,
          borderRadius: BorderRadius.circular(999),
          shadowOverride: SleeplyColors.accentYellow,
        ),
        child: TextField(
          onChanged: histProv.setSearchQuery,
          decoration: const InputDecoration(
            hintText: 'Cari tanggal, hari, atau status tidur...',
            prefixIcon: Icon(LucideIcons.search, size: 18),
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            filled: false,
          ),
        ),
      ),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _FilterChip(
              label: 'Semua',
              active: histProv.filter == HistoryFilter.all,
              onTap: () => histProv.setFilter(HistoryFilter.all),
            ),
            const SizedBox(width: 8),
            _FilterChip(
              label: 'Target Tercapai',
              dotColor: SleeplyColors.catGreen,
              activeColor: SleeplyColors.catGreen,
              active: histProv.filter == HistoryFilter.target,
              onTap: () => histProv.setFilter(HistoryFilter.target),
            ),
            const SizedBox(width: 8),
            _FilterChip(
              label: 'Di bawah $goalShort',
              dotColor: SleeplyColors.accentPurple,
              activeColor: SleeplyColors.accentPurple,
              active: histProv.filter == HistoryFilter.underGoal,
              onTap: () => histProv.setFilter(HistoryFilter.underGoal),
            ),
            const SizedBox(width: 8),
            _FilterChip(
              label: 'Minggu Ini',
              active: histProv.filter == HistoryFilter.thisWeek,
              onTap: () => histProv.setFilter(HistoryFilter.thisWeek),
            ),
            const SizedBox(width: 8),
            _FilterChip(
              label: 'Bulan Ini',
              active: histProv.filter == HistoryFilter.thisMonth,
              onTap: () => histProv.setFilter(HistoryFilter.thisMonth),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
    ];

    if (histProv.isLoading ||
        histProv.errorMessage != null ||
        filtered.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...topControls,
            Expanded(
              child: histProv.isLoading
                  ? const SleeplyLoadingState(
                      message: 'Memuat riwayat tidur...',
                    )
                  : histProv.errorMessage != null
                      ? SleeplyErrorState(
                          title: 'Gagal Memuat Riwayat',
                          message: histProv.errorMessage!,
                          onRetry: () => histProv.loadInitial(uid),
                        )
                      : const SleeplyEmptyState(
                          icon: LucideIcons.searchX,
                          title: 'Tidak Ada Catatan Tidur',
                          description:
                              'Coba ubah kata kunci pencarian atau pilih filter status lainnya.',
                        ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      children: [
        ...topControls,
        ...[
          ...grouped.entries.map((entry) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: Row(
                    children: [
                      Text(
                        entry.key.toUpperCase(),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(child: DashedDivider()),
                    ],
                  ),
                ),
                if (histProv.viewMode == HistoryViewMode.grid)
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: entry.value.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 0.96,
                    ),
                    itemBuilder: (ctx, i) => _HistoryGridCard(
                      record: entry.value[i],
                      sleepGoal: goal,
                    ),
                  )
                else if (histProv.viewMode == HistoryViewMode.tile)
                  ...entry.value.map(
                    (rec) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _HistoryTileCard(record: rec, sleepGoal: goal),
                    ),
                  )
                else
                  ...entry.value.map(
                    (rec) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _HistoryListCard(record: rec, sleepGoal: goal),
                    ),
                  ),
              ],
            );
          }),
          const SizedBox(height: 10),
          if (histProv.hasMore)
            SleeplyPillButton(
              label: histProv.isLoadingMore
                  ? 'Memuat data...'
                  : 'Muat Lebih Banyak',
              icon: LucideIcons.chevronDown,
              isLoading: histProv.isLoadingMore,
              backgroundColor: SleeplyDecorations.cardSurface(context),
              foregroundColor: SleeplyDecorations.inkColor(context),
              onPressed: () async {
                await histProv.loadMore(uid);
                if (context.mounted) {
                  showSleeplyToast(
                    context,
                    'Memuat ${histProv.records.length} riwayat',
                  );
                }
              },
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'Seluruh riwayat tidur sudah ditampilkan',
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
            ),
        ],
      ],
    );
  }
}

class _ViewModeIcon extends StatelessWidget {
  const _ViewModeIcon({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: active ? SleeplyColors.accentYellow : Colors.transparent,
            shape: BoxShape.circle,
            border: active
                ? Border.all(color: SleeplyColors.ink, width: 1.2)
                : null,
          ),
          child: Icon(
            icon,
            size: 16,
            color: active
                ? SleeplyColors.ink
                : SleeplyDecorations.mutedColor(context),
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.active,
    required this.onTap,
    this.dotColor,
    this.activeColor = SleeplyColors.accentYellow,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final Color? dotColor;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: active ? activeColor : SleeplyDecorations.cardSurface(context),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active
                ? SleeplyColors.ink
                : SleeplyDecorations.borderColor(context).withValues(alpha: 0.3),
            width: 1.5,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dotColor != null) ...[
              CircleAvatar(
                radius: 4,
                backgroundColor: active ? Colors.white : dotColor,
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active ? FontWeight.w800 : FontWeight.w700,
                color: active
                    ? SleeplyColors.ink
                    : SleeplyDecorations.mutedColor(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryListCard extends StatelessWidget {
  const _HistoryListCard({required this.record, required this.sleepGoal});

  final SleepRecord record;
  final double sleepGoal;

  @override
  Widget build(BuildContext context) {
    final hit = !record.cancelled && record.durationHours >= sleepGoal;
    final goalShort = DateFormatters.formatGoalShort(sleepGoal);

    return SleeplyCard(
      roundedUniform: true,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: record.cancelled
                  ? SleeplyColors.primary
                  : (hit ? SleeplyColors.catGreen : SleeplyColors.accentPurple),
              shape: BoxShape.circle,
              border: Border.all(color: SleeplyColors.ink, width: 1.5),
            ),
            child: Icon(
              record.cancelled
                  ? LucideIcons.x
                  : (hit ? LucideIcons.check : LucideIcons.moon),
              size: 17,
              color: SleeplyColors.ink,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.dateLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontSize: 13.5, fontWeight: FontWeight.w800),
                ),
                Text(
                  '${record.bedtime} -> ${record.waketime}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                record.durationLabel,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
              const SizedBox(height: 4),
              _StatusPill(
                cancelled: record.cancelled,
                hit: hit,
                underLabel: 'Di bawah $goalShort',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryGridCard extends StatelessWidget {
  const _HistoryGridCard({required this.record, required this.sleepGoal});

  final SleepRecord record;
  final double sleepGoal;

  @override
  Widget build(BuildContext context) {
    final hit = !record.cancelled && record.durationHours >= sleepGoal;
    final goalShort = DateFormatters.formatGoalShort(sleepGoal);

    return SleeplyCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: record.cancelled
                      ? SleeplyColors.primary
                      : (hit ? SleeplyColors.catGreen : SleeplyColors.accentPurple),
                  shape: BoxShape.circle,
                  border: Border.all(color: SleeplyColors.ink, width: 1.5),
                ),
                child: Icon(
                  record.cancelled
                      ? LucideIcons.x
                      : (hit ? LucideIcons.check : LucideIcons.moon),
                  size: 15,
                  color: SleeplyColors.ink,
                ),
              ),
              Flexible(
                child: _StatusPill(
                  cancelled: record.cancelled,
                  hit: hit,
                  underLabel: '< $goalShort',
                  compact: true,
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                record.durationLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                record.dateLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
              Text(
                '${record.bedtime} -> ${record.waketime}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 10.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HistoryTileCard extends StatelessWidget {
  const _HistoryTileCard({required this.record, required this.sleepGoal});

  final SleepRecord record;
  final double sleepGoal;

  @override
  Widget build(BuildContext context) {
    final hit = !record.cancelled && record.durationHours >= sleepGoal;
    final accent = record.cancelled
        ? SleeplyColors.primary
        : (hit ? SleeplyColors.catGreen : SleeplyColors.accentPurple);

    return SleeplyCard(
      roundedUniform: true,
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          children: [
            Container(width: 5, color: accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            record.dateLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            '${record.bedtime} -> ${record.waketime}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontSize: 11,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ],
                      ),
                    ),
                    _StatusPill(
                      cancelled: record.cancelled,
                      hit: hit,
                      underLabel: '${record.durationHours.toStringAsFixed(1)} Jam',
                      targetLabel: '${record.durationHours.toStringAsFixed(1)} Jam',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.cancelled,
    required this.hit,
    required this.underLabel,
    this.targetLabel = 'Target Tercapai',
    this.compact = false,
  });

  final bool cancelled;
  final bool hit;
  final String underLabel;
  final String targetLabel;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final bg = cancelled
        ? SleeplyColors.dangerBg
        : (hit ? SleeplyColors.successBg : SleeplyColors.purplePillBg);
    final fg = cancelled
        ? SleeplyColors.dangerFg
        : (hit ? SleeplyColors.successFg : SleeplyColors.purplePillFg);
    final text = cancelled ? 'Dibatalkan' : (hit ? (compact ? 'Tercapai' : targetLabel) : underLabel);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: SleeplyColors.ink, width: 1),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}
