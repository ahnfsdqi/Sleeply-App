import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/settings_provider.dart';
import '../../theme/sleeply_decorations.dart';
import '../../theme/sleeply_theme.dart';
import '../../utils/date_formatters.dart';
import '../sleeply_button.dart';
import '../sleeply_toast.dart';
import '../wheel_duration_picker.dart';

Future<void> showSleepGoalModal(BuildContext context) async {
  final currentGoal = context.read<SettingsProvider>().settings.sleepGoal;
  final (h, m) = DateFormatters.splitHoursMinutes(currentGoal);
  var tempHours = h.clamp(4, 8);
  var tempMinutes = tempHours == 8 ? 0 : m;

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
                    color: SleeplyColors.accentPurple,
                    shape: BoxShape.circle,
                    border: Border.all(color: SleeplyColors.ink, width: 1.5),
                  ),
                  child: const Icon(
                    LucideIcons.target,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Target Durasi Tidur',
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
              'Pilih target durasi tidur harian (4 hingga 8 jam). Perubahan otomatis memperbarui status di Dashboard, Riwayat Tidur, dan Laporan Tidur.',
              style: Theme.of(ctx)
                  .textTheme
                  .bodySmall
                  ?.copyWith(fontSize: 12, height: 1.45),
            ),
            const SizedBox(height: 16),
            WheelDurationPicker(
              initialHours: tempHours,
              initialMinutes: tempMinutes,
              onChanged: (hours, minutes) {
                setModalState(() {
                  tempHours = hours;
                  tempMinutes = minutes;
                });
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
                    label: 'Simpan Target',
                    onPressed: () async {
                      await ctx
                          .read<SettingsProvider>()
                          .updateSleepGoal(tempHours, tempMinutes);
                      if (ctx.mounted) {
                        final saved = ctx
                            .read<SettingsProvider>()
                            .settings
                            .sleepGoal;
                        Navigator.of(ctx).pop();
                        showSleeplyToast(
                          context,
                          'Target durasi tidur diperbarui ke ${DateFormatters.formatGoalHours(saved)}',
                        );
                      }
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
