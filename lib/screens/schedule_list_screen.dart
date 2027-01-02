import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../models/sleep_schedule.dart';
import '../providers/auth_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';
import '../widgets/modals/confirm_dialog.dart';
import '../widgets/sleeply_button.dart';
import '../widgets/sleeply_card.dart';
import '../widgets/sleeply_toast.dart';
import '../widgets/state_placeholders.dart';
import 'schedule_form_screen.dart';

class ScheduleListScreen extends StatelessWidget {
  const ScheduleListScreen({super.key});

  void _openForm(BuildContext context, {SleepSchedule? editing}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ScheduleFormScreen(editingSchedule: editing),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final schedProv = context.watch<ScheduleProvider>();
    final auth = context.read<AuthProvider>();
    final settings = context.watch<SettingsProvider>().settings;
    final uid = auth.user?.uid ?? 'local-user';

    final headerWidgets = <Widget>[
      Text(
        'Jadwal Tidur',
        style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize: 24),
      ),
      const SizedBox(height: 2),
      Text(
        'Sinkronisasi Cloud Firestore & pengaturan Jamendo API.',
        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12),
      ),
      const SizedBox(height: 12),
      SleeplyPillButton(
        label: 'Tambah Jadwal Tidur',
        icon: LucideIcons.plus,
        withHardShadow: true,
        onPressed: () => _openForm(context),
      ),
      const SizedBox(height: 16),
    ];

    if (schedProv.isLoading ||
        schedProv.errorMessage != null ||
        schedProv.schedules.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...headerWidgets,
            Expanded(
              child: schedProv.isLoading
                  ? const SleeplyLoadingState(
                      message: 'Memuat jadwal tidur dari cloud...',
                    )
                  : schedProv.errorMessage != null
                      ? SleeplyErrorState(
                          title: 'Gagal Memuat Jadwal',
                          message: schedProv.errorMessage!,
                          onRetry: () => schedProv.loadSchedules(uid, settings),
                        )
                      : SleeplyEmptyState(
                          icon: LucideIcons.calendar,
                          title: 'Belum Ada Jadwal Tidur',
                          description:
                              'Tekan tombol "Tambah Jadwal Tidur" untuk membuat jadwal pertamamu.',
                          actionLabel: 'Buat Jadwal',
                          onAction: () => _openForm(context),
                        ),
            ),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      children: [
        ...headerWidgets,
        ...schedProv.schedules.map((s) {
            final sleepTrack = schedProv.getTrackById(s.sleepMusicId);
            final wakeTone = schedProv.getWakeToneById(s.wakeMusicId);
            final headerBg = s.active
                ? SleeplyColors.softPurpleSurface
                : SleeplyDecorations.softCreamSurface(context);

            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: SleeplyCard(
                padding: EdgeInsets.zero,
                roundedUniform: !s.active,
                shadowColor: s.active ? SleeplyColors.accentBlue : null,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      color: headerBg,
                      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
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
                                    color: s.active
                                        ? SleeplyColors.deepPurple
                                        : SleeplyDecorations.cardSurface(context),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: s.active
                                          ? SleeplyColors.ink
                                          : SleeplyDecorations.borderColor(context)
                                              .withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Text(
                                    s.active ? 'AKTIF' : 'NONAKTIF',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: s.active
                                          ? Colors.white
                                          : SleeplyDecorations.mutedColor(context),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  s.label,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontSize: 18),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${s.bedtime} - ${s.waketime}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(
                                        fontSize: 24,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                                if (s.active) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Aktif berikutnya: '
                                    '${s.nextActivationLabel(DateTime.now())}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: SleeplyColors.deepPurple,
                                        ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          SleeplySwitch(
                            value: s.active,
                            semanticLabel: 'Aktifkan ${s.label}',
                            onChanged: (_) async {
                              final err = await schedProv.toggleScheduleStatus(
                                uid,
                                s.id,
                                settings,
                              );
                              if (!context.mounted) return;
                              if (err != null) {
                                showSleeplyToast(context, err);
                              } else {
                                showSleeplyToast(
                                  context,
                                  '${s.label} ${!s.active ? 'diaktifkan' : 'dinonaktifkan'}',
                                );
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const DashedDivider(),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: s.days
                                .map(
                                  (d) => Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: SleeplyDecorations.softCreamSurface(
                                        context,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: SleeplyDecorations.borderColor(
                                          context,
                                        ).withValues(alpha: 0.3),
                                      ),
                                    ),
                                    child: Text(
                                      d,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 12),
                          DashedBorderBox(
                            borderRadius: 16,
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      LucideIcons.music,
                                      size: 14,
                                      color: SleeplyColors.primary,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Tidur (Jamendo): ${sleepTrack.title} - ${sleepTrack.artist}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    const Icon(
                                      LucideIcons.alarmClock,
                                      size: 14,
                                      color: SleeplyColors.accentBlue,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Nada Alarm: ${wakeTone.title}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          const DashedDivider(),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              SleeplyPillButton(
                                label: 'Edit',
                                icon: LucideIcons.pencil,
                                minHeight: 38,
                                withHardShadow: true,
                                onPressed: () =>
                                    _openForm(context, editing: s),
                              ),
                              const SizedBox(width: 8),
                              SleeplyPillButton(
                                label: 'Hapus',
                                icon: LucideIcons.trash2,
                                minHeight: 38,
                                backgroundColor:
                                    SleeplyDecorations.cardSurface(context),
                                foregroundColor: SleeplyColors.dangerFg,
                                onPressed: () async {
                                  final confirmed =
                                      await showSleeplyConfirmDialog(
                                    context,
                                    title: 'Hapus Jadwal Tidur?',
                                    description:
                                        'Jadwal "${s.label}" (${s.bedtime} - ${s.waketime}) akan dihapus permanen dari cloud.',
                                    confirmColor: SleeplyColors.dangerBg,
                                    confirmForeground: SleeplyColors.dangerFg,
                                  );
                                  if (confirmed && context.mounted) {
                                    await schedProv.deleteSchedule(
                                      uid,
                                      s.id,
                                      settings,
                                    );
                                    if (context.mounted) {
                                      showSleeplyToast(
                                        context,
                                        'Jadwal tidur dihapus',
                                      );
                                    }
                                  }
                                },
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
