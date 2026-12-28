import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/settings_provider.dart';
import '../services/notification_service.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';
import '../widgets/sleeply_button.dart';
import '../widgets/sleeply_card.dart';
import '../widgets/sleeply_toast.dart';
import '../widgets/wheel_duration_picker.dart';

class NotifAlarmSettingsScreen extends StatefulWidget {
  const NotifAlarmSettingsScreen({super.key});

  @override
  State<NotifAlarmSettingsScreen> createState() =>
      _NotifAlarmSettingsScreenState();
}

class _NotifAlarmSettingsScreenState extends State<NotifAlarmSettingsScreen> {
  static const List<int> _reminderPresets = [5, 10, 15, 30, 60];
  static const List<int> _snoozePresets = [5, 10, 15, 30];

  late int _reminderMinutes;
  late bool _wakeAlarmEnabled;
  late int _snoozeMinutes;
  late String _repeatCount;

  @override
  void initState() {
    super.initState();
    final s = context.read<SettingsProvider>().settings;
    _reminderMinutes = s.reminderMinutes;
    _wakeAlarmEnabled = s.wakeAlarmEnabled;
    _snoozeMinutes = s.snoozeMinutes;
    _repeatCount = s.repeatCount;
  }

  Future<void> _openCustomMinutesDialog({required bool isSnooze}) async {
    var tempVal = (isSnooze ? _snoozeMinutes : _reminderMinutes).clamp(1, 60);
    final saved = await showDialog<int>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: SleeplyCard(
            roundedUniform: true,
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isSnooze ? 'Kustom Interval Tunda' : 'Kustom Pengingat',
                      style: Theme.of(ctx)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontSize: 17),
                    ),
                    SleeplyIconCircleButton(
                      icon: LucideIcons.x,
                      semanticLabel: 'Tutup',
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                WheelMinutesPicker(
                  initialMinutes: tempVal,
                  onChanged: (v) => tempVal = v,
                ),
                const SizedBox(height: 16),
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
                    const SizedBox(width: 10),
                    Expanded(
                      child: SleeplyPillButton(
                        label: 'Simpan',
                        onPressed: () => Navigator.of(ctx).pop(tempVal),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved != null && mounted) {
      setState(() {
        if (isSnooze) {
          _snoozeMinutes = saved;
        } else {
          _reminderMinutes = saved;
        }
      });
    }
  }

  Future<void> _saveSettings() async {
    final settingsProv = context.read<SettingsProvider>();
    final schedProv = context.read<ScheduleProvider>();
    final notifSvc = context.read<NotificationService>();

    await settingsProv.updateNotifAlarmSettings(
      reminderMinutes: _reminderMinutes,
      wakeAlarmEnabled: _wakeAlarmEnabled,
      snoozeMinutes: _snoozeMinutes,
      repeatCount: _repeatCount,
    );
    var notificationAllowed = true;
    var exactAllowed = true;
    if (settingsProv.settings.notifications) {
      notificationAllowed = await notifSvc.requestNotificationPermission();
      if (notificationAllowed) {
        // Izin alarm presisi diminta dari aksi Simpan pengguna, bukan diam-diam
        // saat aplikasi baru dibuka.
        exactAllowed = await notifSvc.requestExactAlarmPermissionIfNeeded();
      }
    }

    final synced = await notifSvc.syncSchedulesNotifications(
      schedules: schedProv.schedules,
      settings: settingsProv.settings,
    );

    if (!mounted) return;
    final message = !notificationAllowed || !synced
        ? 'Pengaturan tersimpan, tetapi izin notifikasi Android belum aktif.'
        : !exactAllowed
            ? 'Pengingat disimpan. Android dapat mengirim sedikit terlambat karena alarm presisi belum diizinkan.'
            : 'Notifikasi ($_reminderMinutes mnt) & alarm berhasil dijadwalkan';
    showSleeplyToast(context, message);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isReminderCustom = !_reminderPresets.contains(_reminderMinutes);
    final isSnoozeCustom = !_snoozePresets.contains(_snoozeMinutes);

    return Scaffold(
      body: SleeplyTexturedBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
                    child: Row(
                      children: [
                        SleeplyIconCircleButton(
                          icon: LucideIcons.arrowLeft,
                          semanticLabel: 'Kembali ke Pengaturan',
                          backgroundColor:
                              SleeplyDecorations.cardSurface(context),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pengaturan Notifikasi & Alarm',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontSize: 19),
                              ),
                              Text(
                                'Sesuaikan jeda pengingat sebelum tidur serta pengaturan alarm bangun.',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(fontSize: 11.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                      children: [
                        SleeplyCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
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
                                            color: SleeplyColors.ink,
                                            width: 1.5,
                                          ),
                                        ),
                                        child: const Icon(
                                          LucideIcons.clock,
                                          size: 16,
                                          color: SleeplyColors.ink,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        'Pengingat Sebelum Sleep Lock',
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleMedium
                                            ?.copyWith(fontSize: 14),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: SleeplyDecorations.softCreamSurface(
                                        context,
                                      ),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: SleeplyColors.ink,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Text(
                                      '$_reminderMinutes mnt',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Pilih jeda waktu pengingat otomatis sebelum layar terkunci masuk mode tidur.',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(fontSize: 11.5),
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  ..._reminderPresets.map((mins) {
                                    final active = _reminderMinutes == mins;
                                    return _ChipButton(
                                      label: '$mins mnt',
                                      active: active,
                                      onTap: () => setState(
                                        () => _reminderMinutes = mins,
                                      ),
                                    );
                                  }),
                                  _ChipButton(
                                    label: isReminderCustom
                                        ? 'Kustom ($_reminderMinutes mnt)'
                                        : 'Kustom',
                                    active: isReminderCustom,
                                    icon: LucideIcons.slidersHorizontal,
                                    onTap: () => _openCustomMinutesDialog(
                                      isSnooze: false,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        SleeplyCard(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: SleeplyColors.primary,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: SleeplyColors.ink,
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
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Alarm Selesai Sleep Lock',
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(fontSize: 14),
                                        ),
                                        Text(
                                          'Berbunyi otomatis saat kunci layar selesai.',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(fontSize: 11),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SleeplySwitch(
                                    value: _wakeAlarmEnabled,
                                    semanticLabel: 'Alarm Selesai Sleep Lock',
                                    onChanged: (v) =>
                                        setState(() => _wakeAlarmEnabled = v),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              const DashedDivider(),
                              const SizedBox(height: 12),
                              IgnorePointer(
                                ignoring: !_wakeAlarmEnabled,
                                child: Opacity(
                                  opacity: _wakeAlarmEnabled ? 1.0 : 0.45,
                                  child: Column(
                                    children: [
                                      _RadioSectionBox(
                                        title: 'Interval Tunda (Snooze)',
                                        badge: '$_snoozeMinutes menit',
                                        children: [
                                          ..._snoozePresets.map(
                                            (m) => _RadioRow(
                                              label: '$m menit',
                                              selected: _snoozeMinutes == m,
                                              onTap: () => setState(
                                                () => _snoozeMinutes = m,
                                              ),
                                            ),
                                          ),
                                          _RadioRow(
                                            label: isSnoozeCustom
                                                ? 'Kustom ($_snoozeMinutes menit)'
                                                : 'Kustom',
                                            selected: isSnoozeCustom,
                                            onTap: () =>
                                                _openCustomMinutesDialog(
                                              isSnooze: true,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 12),
                                      _RadioSectionBox(
                                        title: 'Pengulangan (Repeat)',
                                        badge: _repeatCount == '5'
                                            ? '5 kali'
                                            : (_repeatCount == 'forever'
                                                ? 'Terus menerus'
                                                : '3 kali'),
                                        children: [
                                          _RadioRow(
                                            label: '3 kali',
                                            selected: _repeatCount == '3',
                                            onTap: () => setState(
                                              () => _repeatCount = '3',
                                            ),
                                          ),
                                          _RadioRow(
                                            label: '5 kali',
                                            selected: _repeatCount == '5',
                                            onTap: () => setState(
                                              () => _repeatCount = '5',
                                            ),
                                          ),
                                          _RadioRow(
                                            label: 'Terus menerus',
                                            selected: _repeatCount == 'forever',
                                            onTap: () => setState(
                                              () => _repeatCount = 'forever',
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            Expanded(
                              child: SleeplyPillButton(
                                label: 'Batal',
                                backgroundColor:
                                    SleeplyDecorations.cardSurface(context),
                                foregroundColor:
                                    SleeplyDecorations.inkColor(context),
                                onPressed: () => Navigator.of(context).pop(),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: SleeplyPillButton(
                                label: 'Simpan',
                                withHardShadow: true,
                                onPressed: _saveSettings,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChipButton extends StatelessWidget {
  const _ChipButton({
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: SleeplyColors.ink),
              const SizedBox(width: 5),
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

class _RadioSectionBox extends StatelessWidget {
  const _RadioSectionBox({
    required this.title,
    required this.badge,
    required this.children,
  });

  final String title;
  final String badge;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SleeplyDecorations.softCreamSurface(context),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: SleeplyDecorations.borderColor(context),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: SleeplyDecorations.cardSurface(context),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: SleeplyDecorations.borderColor(context)
                        .withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }
}

class _RadioRow extends StatelessWidget {
  const _RadioRow({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? SleeplyColors.accentYellow
                : SleeplyDecorations.cardSurface(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? SleeplyColors.ink
                  : SleeplyDecorations.borderColor(context)
                      .withValues(alpha: 0.25),
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                  color: selected
                      ? SleeplyColors.ink
                      : SleeplyDecorations.mutedColor(context),
                ),
              ),
              Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? SleeplyColors.ink
                        : SleeplyDecorations.mutedColor(context),
                    width: 1.5,
                  ),
                ),
                alignment: Alignment.center,
                child: selected
                    ? const CircleAvatar(
                        radius: 4,
                        backgroundColor: SleeplyColors.ink,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
