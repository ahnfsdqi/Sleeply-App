import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../providers/schedule_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/notification_service.dart';
import '../../theme/sleeply_decorations.dart';
import '../../theme/sleeply_theme.dart';
import '../sleeply_button.dart';
import '../sleeply_toast.dart';
import '../wheel_duration_picker.dart';

/// Bottom sheet neo-brutalism untuk mengatur jeda pengingat (1-60 menit)
/// sebelum Sleep Lock dimulai. Struktur identik dengan [showSleepGoalModal].
Future<void> showReminderModal(BuildContext context) async {
  final currentMinutes = context
      .read<SettingsProvider>()
      .settings
      .reminderMinutes
      .clamp(1, 60);
  var tempMinutes = currentMinutes;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => Container(
        decoration: BoxDecoration(
          color: SleeplyDecorations.cardSurface(ctx),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(
            color: SleeplyDecorations.borderColor(ctx),
            width: 1.5,
          ),
        ),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: SleeplyColors.accentYellow,
                    shape: BoxShape.circle,
                    border: Border.all(color: SleeplyColors.ink, width: 1.5),
                  ),
                  child: const Icon(
                    LucideIcons.bell,
                    color: SleeplyColors.ink,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Notifikasi Pengingat',
                    style: Theme.of(ctx)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontSize: 19),
                  ),
                ),
                SleeplyIconCircleButton(
                  icon: LucideIcons.x,
                  semanticLabel: 'Tutup',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Pilih berapa menit sebelum Sleep Lock dimulai untuk menerima pengingat tidur (1 hingga 60 menit).',
              style: Theme.of(ctx)
                  .textTheme
                  .bodySmall
                  ?.copyWith(fontSize: 12, height: 1.45),
            ),
            const SizedBox(height: 16),
            WheelMinutesPicker(
              initialMinutes: tempMinutes,
              onChanged: (minutes) {
                setModalState(() => tempMinutes = minutes);
              },
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: SleeplyPillButton(
                    label: 'Batal',
                    backgroundColor: SleeplyDecorations.cardSurface(ctx),
                    foregroundColor: SleeplyDecorations.inkColor(ctx),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SleeplyPillButton(
                    label: 'Simpan Pengingat',
                    onPressed: () async {
                      final settingsProv = ctx.read<SettingsProvider>();
                      final schedProv = ctx.read<ScheduleProvider>();
                      final notifSvc = ctx.read<NotificationService>();

                      await settingsProv.updateReminderMinutes(tempMinutes);
                      final notificationAllowed =
                          await notifSvc.requestNotificationPermission();
                      var exactAllowed = true;
                      if (notificationAllowed) {
                        exactAllowed =
                            await notifSvc.requestExactAlarmPermissionIfNeeded();
                      }
                      final synced = await schedProv.refreshScheduling(
                        settingsProv.settings,
                      );

                      if (!ctx.mounted) return;
                      final saved = settingsProv.settings.reminderMinutes;
                      Navigator.of(ctx).pop();
                      final message =
                          !notificationAllowed || !synced
                              ? 'Pengingat $saved mnt tersimpan, tetapi izin notifikasi Android belum aktif.'
                              : !exactAllowed
                              ? 'Pengingat $saved mnt disimpan. Android dapat mengirim sedikit terlambat karena alarm presisi belum diizinkan.'
                              : 'Notifikasi pengingat $saved menit sebelum tidur dijadwalkan';
                      showSleeplyToast(context, message);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
