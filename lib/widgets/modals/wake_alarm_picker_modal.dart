import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../models/wake_alarm_tone.dart';
import '../../services/audio_service.dart';
import '../../theme/sleeply_decorations.dart';
import '../../theme/sleeply_theme.dart';
import '../sleeply_button.dart';
import '../sleeply_card.dart';

IconData alarmToneIcon(String key) {
  switch (key) {
    case 'siren':
      return LucideIcons.siren;
    case 'radar':
      return LucideIcons.radar;
    case 'bellRing':
      return LucideIcons.bellRing;
    case 'ship':
      return LucideIcons.ship;
    case 'megaphone':
      return LucideIcons.megaphone;
    case 'sunrise':
      return LucideIcons.sunrise;
    case 'flame':
      return LucideIcons.flame;
    case 'disc':
      return LucideIcons.disc;
    case 'drum':
      return LucideIcons.drum;
    default:
      return LucideIcons.alarmClock;
  }
}

Future<String?> showWakeAlarmPickerModal(
  BuildContext context, {
  required String selectedToneId,
}) async {
  final audioService = context.read<SleepAudioService>();
  final picked = await showDialog<String>(
    context: context,
    builder: (ctx) => _WakeAlarmPickerDialog(initialSelectedId: selectedToneId),
  );
  await audioService.stopAll();
  return picked;
}

class _WakeAlarmPickerDialog extends StatefulWidget {
  const _WakeAlarmPickerDialog({required this.initialSelectedId});

  final String initialSelectedId;

  @override
  State<_WakeAlarmPickerDialog> createState() => _WakeAlarmPickerDialogState();
}

class _WakeAlarmPickerDialogState extends State<_WakeAlarmPickerDialog> {
  late String _selectedId;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.initialSelectedId;
  }

  Future<void> _selectAndPlay(WakeAlarmTone tone) async {
    setState(() => _selectedId = tone.id);
    await context.read<SleepAudioService>().playWakeAlarm(
          tone,
          context: 'preview-wake',
          loop: false,
        );
  }

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<SleepAudioService>();
    const tones = WakeAlarmTone.defaultTones;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400, maxHeight: 560),
        child: SleeplyCard(
          roundedUniform: true,
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: SleeplyColors.accentBlue,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: SleeplyDecorations.borderColor(context),
                        width: 1.5,
                      ),
                    ),
                    child: const Icon(
                      LucideIcons.alarmClock,
                      size: 16,
                      color: SleeplyColors.ink,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Pilih Nada Alarm',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontSize: 17),
                    ),
                  ),
                  SleeplyIconCircleButton(
                    icon: LucideIcons.x,
                    semanticLabel: 'Tutup',
                    onPressed: () => Navigator.of(context).pop(_selectedId),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Ketuk salah satu nada alarm di bawah untuk memilih dan mendengarkan suaranya secara otomatis.',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontSize: 11.5),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.separated(
                  itemCount: tones.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (ctx, idx) {
                    final tone = tones[idx];
                    final isSelected = tone.id == _selectedId;
                    final isPlaying = audio.isPlaying(tone.id, 'preview-wake');

                    return InkWell(
                      onTap: () => _selectAndPlay(tone),
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? SleeplyColors.accentYellow.withValues(alpha: 0.3)
                              : SleeplyDecorations.cardSurface(ctx),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected
                                ? SleeplyDecorations.borderColor(ctx)
                                : SleeplyDecorations.borderColor(ctx)
                                    .withValues(alpha: 0.25),
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: Color(tone.bgColorHex),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: SleeplyColors.ink,
                                  width: 1.5,
                                ),
                              ),
                              child: Icon(
                                alarmToneIcon(tone.iconKey),
                                size: 20,
                                color: Color(tone.fgColorHex),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tone.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(ctx)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                  Text(
                                    tone.subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(ctx)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (isPlaying)
                              const Icon(
                                LucideIcons.bellRing,
                                size: 18,
                                color: SleeplyColors.accentBlue,
                              )
                            else if (isSelected)
                              Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: SleeplyColors.accentYellow,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: SleeplyColors.ink,
                                    width: 1.5,
                                  ),
                                ),
                                child: const Icon(
                                  LucideIcons.check,
                                  size: 13,
                                  color: SleeplyColors.ink,
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              SleeplyPillButton(
                label: 'Selesai Memilih',
                onPressed: () => Navigator.of(context).pop(_selectedId),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
