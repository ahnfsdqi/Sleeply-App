import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/history_provider.dart';
import '../providers/notification_log_provider.dart';
import '../providers/report_provider.dart';
import '../providers/schedule_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/sleep_session_provider.dart';
import '../services/device_admin_service.dart';
import '../services/notification_service.dart';
import '../theme/sleeply_theme.dart';
import '../utils/date_formatters.dart';
import '../widgets/modals/confirm_dialog.dart';
import '../widgets/modals/device_admin_modal.dart';
import '../widgets/modals/profile_edit_modal.dart';
import '../widgets/modals/sleep_goal_modal.dart';
import '../widgets/modals/sleep_lock_permission_modal.dart';
import '../widgets/sleeply_button.dart';
import '../widgets/sleeply_card.dart';
import '../widgets/sleeply_toast.dart';
import 'notif_alarm_settings_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.onReplayOnboarding,
    required this.onLoggedOut,
  });

  final VoidCallback onReplayOnboarding;
  final VoidCallback onLoggedOut;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final settingsProv = context.watch<SettingsProvider>();
    final settings = settingsProv.settings;
    final user = auth.user;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 108),
      children: [
        Text(
          'Pengaturan & Izin Sistem',
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(fontSize: 24),
        ),
        const SizedBox(height: 2),
        Text(
          'Kelola izin Device Administrator, Notifikasi, Panduan Aplikasi, dan Akun.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 12),
        ),
        const SizedBox(height: 14),
        SleeplyCard(
          roundedUniform: true,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => showProfileEditModal(context),
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: SleeplyColors.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: SleeplyColors.ink, width: 1.5),
                  ),
                  clipBehavior: Clip.antiAlias,
                  alignment: Alignment.center,
                  child: _buildAvatar(user?.avatar, user?.initial ?? 'M'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user?.name ?? 'Pengguna Sleeply',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontSize: 15.5),
                    ),
                    Text(
                      user?.email ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(fontSize: 12),
                    ),
                  ],
                ),
              ),
              SleeplyPillButton(
                label: 'Edit',
                icon: LucideIcons.pencil,
                minHeight: 40,
                onPressed: () => showProfileEditModal(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        SleeplyAccentFrame(
          frameColor: SleeplyColors.accentBlue,
          child: Column(
            children: [
              _SettingsActionTile(
                icon: LucideIcons.target,
                iconBg: SleeplyColors.accentPurple,
                iconFg: Colors.white,
                title: 'Target Durasi Tidur',
                subtitle: 'Atur target durasi tidur harian (4-8 jam) untuk evaluasi otomatis.',
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: SleeplyColors.purplePillBg,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: SleeplyColors.accentPurple.withValues(
                            alpha: 0.4,
                          ),
                        ),
                      ),
                      child: Text(
                        DateFormatters.formatGoalHours(settings.sleepGoal),
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: SleeplyColors.purplePillFg,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(LucideIcons.chevronRight, size: 16),
                  ],
                ),
                onTap: () => showSleepGoalModal(context),
              ),
              const SizedBox(height: 10),
              _SettingsSwitchTile(
                icon: LucideIcons.shieldCheck,
                iconBg: SleeplyColors.primary,
                iconFg: SleeplyColors.ink,
                title: 'Device Administrator',
                subtitle: 'Kunci layar otomatis (DevicePolicyManager). Matikan sebelum uninstall.',
                value: settings.deviceAdmin,
                onChanged: (next) async {
                  if (next) {
                    final approved = await showDeviceAdminPermissionDialog(
                      context,
                    );

                    if (approved && context.mounted) {
                      final ok = await settingsProv.enableDeviceAdmin();

                      if (ok && context.mounted) {
                        // Bila overlay belum aktif, tampilkan panduan izin.
                        await ensureSleepLockPermissions(context);
                      }

                      if (context.mounted) {
                        showSleeplyToast(
                          context,
                          ok
                              ? 'Izin DevicePolicyManager berhasil diaktifkan!'
                              : 'Izin Device Administrator dibatalkan',
                        );
                      }
                    }
                  } else {
                    await settingsProv.disableDeviceAdmin();

                    if (context.mounted) {
                      showSleeplyToast(
                        context,
                        'Izin Device Administrator dinonaktifkan (aman untuk uninstall)',
                      );
                    }
                  }
                },
              ),
              const SizedBox(height: 10),
              const _SleepLockPermissionSummaryTile(),
              const SizedBox(height: 10),
              _SettingsSwitchTile(
                icon: LucideIcons.bell,
                iconBg: SleeplyColors.accentYellow,
                iconFg: SleeplyColors.ink,
                title: 'Notifikasi Pengingat',
                subtitle: settings.notifications
                    ? 'Pengingat ${settings.reminderMinutes} mnt sebelum tidur - Alarm ${settings.wakeAlarmEnabled ? 'aktif' : 'nonaktif'}.'
                    : 'Notifikasi nonaktif - Alarm ${settings.wakeAlarmEnabled ? 'aktif' : 'nonaktif'}.',
                value: settings.notifications,
                onTapBody: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const NotifAlarmSettingsScreen(),
                  ),
                ),
                onChanged: (_) async {
                  final notifService = context.read<NotificationService>();
                  final scheduleProvider = context.read<ScheduleProvider>();

                  await settingsProv.toggleNotifications();

                  if (settingsProv.settings.notifications) {
                    await notifService.requestNotificationPermission();
                  }

                  final synced = await scheduleProvider.refreshScheduling(
                    settingsProv.settings,
                  );

                  if (!context.mounted) return;

                  final message = !settingsProv.settings.notifications
                      ? 'Notifikasi pengingat dimatikan'
                      : synced
                      ? 'Notifikasi pengingat diaktifkan dan dijadwalkan'
                      : 'Izin notifikasi belum aktif. Periksa Pengaturan Android.';

                  showSleeplyToast(context, message);
                },
              ),
              const SizedBox(height: 10),
              _SettingsSwitchTile(
                icon: settings.isDark ? LucideIcons.moon : LucideIcons.sun,
                iconBg: settings.isDark
                    ? SleeplyColors.accentPurple
                    : SleeplyColors.accentYellow,
                iconFg: settings.isDark ? Colors.white : SleeplyColors.ink,
                title: 'Tema Tampilan',
                subtitle: settings.isDark
                    ? 'Mode Gelap aktif - Nyaman untuk mata di malam hari.'
                    : 'Mode Terang aktif - Nyaman untuk siang hari.',
                value: settings.isDark,
                activeTrackColor: SleeplyColors.accentPurple,
                onChanged: (_) async {
                  await settingsProv.toggleTheme();

                  if (context.mounted) {
                    showSleeplyToast(
                      context,
                      settingsProv.isDark
                          ? 'Mode Gelap diaktifkan'
                          : 'Mode Terang diaktifkan',
                    );
                  }
                },
              ),
              const SizedBox(height: 10),
              _SettingsActionTile(
                icon: LucideIcons.bookOpen,
                iconBg: SleeplyColors.primary,
                iconFg: SleeplyColors.ink,
                title: 'Panduan Aplikasi',
                subtitle: 'Pelajari ulang penjadwalan & Jamendo API',
                trailing: const Icon(LucideIcons.chevronRight, size: 16),
                onTap: onReplayOnboarding,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SleeplyPillButton(
          label: 'Keluar Akun (Logout)',
          icon: LucideIcons.logOut,
          backgroundColor: SleeplyColors.accentBlue,
          foregroundColor: SleeplyColors.ink,
          withHardShadow: true,
          onPressed: () async {
            final confirmed = await showSleeplyConfirmDialog(
              context,
              title: 'Keluar Akun?',
              description: 'Sesi autentikasi Sleeply akan dihapus dari perangkat dan kamu akan diarahkan kembali ke halaman Login.',
              confirmColor: SleeplyColors.primary,
              confirmForeground: SleeplyColors.ink,
            );

            if (confirmed && context.mounted) {
              // Bersihkan seluruh state memori provider sebelum logout agar
              // akun berikutnya dimulai 100% kosong tanpa sisa data akun lama.
              final historyProv = context.read<HistoryProvider>();
              final reportProv = context.read<ReportProvider>();
              final scheduleProv = context.read<ScheduleProvider>();
              final notifLogProv = context.read<NotificationLogProvider>();
              final sessionProv = context.read<SleepSessionProvider>();
              final currentSettings = settingsProv.settings;

              await scheduleProv.reset(settings: currentSettings);
              historyProv.reset();
              reportProv.reset();
              notifLogProv.resetMemory();
              await sessionProv.resetForAccount();
              await auth.signOut();

              if (context.mounted) {
                showSleeplyToast(context, 'Berhasil keluar dari akun Sleeply');
                onLoggedOut();
              }
            }
          },
        ),
      ],
    );
  }

  Widget _buildAvatar(String? path, String initial) {
    if (path == null || path.isEmpty) {
      return Text(
        initial,
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: SleeplyColors.ink,
        ),
      );
    }

    if (!kIsWeb && !path.startsWith('http')) {
      return Image.file(File(path), fit: BoxFit.cover, width: 54, height: 54);
    }

    return Image.network(path, fit: BoxFit.cover, width: 54, height: 54);
  }
}

class _SleepLockPermissionSummaryTile extends StatefulWidget {
  const _SleepLockPermissionSummaryTile();

  @override
  State<_SleepLockPermissionSummaryTile> createState() =>
      _SleepLockPermissionSummaryTileState();
}

class _SleepLockPermissionSummaryTileState
    extends State<_SleepLockPermissionSummaryTile> {
  bool? _overlayGranted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshOverlay());
  }

  Future<void> _refreshOverlay() async {
    if (!mounted) return;
    final granted = await context
        .read<DeviceAdminService>()
        .isOverlayPermissionGranted();
    if (!mounted) return;
    setState(() => _overlayGranted = granted);
  }

  @override
  Widget build(BuildContext context) {
    final adminActive = context.watch<SettingsProvider>().settings.deviceAdmin;
    final overlayActive = _overlayGranted ?? false;
    final allActive = adminActive && overlayActive;
    final statusText = allActive
        ? 'Overlay & Device Admin aktif — Sleep Lock siap berjalan otomatis.'
        : 'Overlay: ${overlayActive ? 'aktif' : 'belum aktif'} • Device Admin: ${adminActive ? 'aktif' : 'belum aktif'}. Ketuk untuk panduan izin.';

    return _SettingsActionTile(
      icon: LucideIcons.shieldAlert,
      iconBg: allActive ? SleeplyColors.catGreen : SleeplyColors.accentYellow,
      iconFg: SleeplyColors.ink,
      title: 'Izin Sleep Lock (Overlay & Device Admin)',
      subtitle: statusText,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: allActive
                  ? SleeplyColors.successBg
                  : SleeplyColors.accentYellow.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: SleeplyColors.ink.withValues(alpha: 0.35),
                width: 1.2,
              ),
            ),
            child: Text(
              allActive ? 'Aktif' : 'Perlu Izin',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: allActive
                    ? SleeplyColors.successFg
                    : SleeplyColors.ink,
              ),
            ),
          ),
          const SizedBox(width: 6),
          const Icon(LucideIcons.chevronRight, size: 16),
        ],
      ),
      onTap: () async {
        final ready = await ensureSleepLockPermissions(context);
        await _refreshOverlay();
        if (!context.mounted) return;
        showSleeplyToast(
          context,
          ready
              ? 'Semua izin Sleep Lock sudah aktif'
              : 'Izin Sleep Lock belum lengkap. Ikuti panduan untuk mengaktifkannya.',
        );
      },
    );
  }
}

class _SettingsActionTile extends StatelessWidget {
  const _SettingsActionTile({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: SleeplyInnerCard(
        borderRadius: 18,
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: iconBg,
                shape: BoxShape.circle,
                border: Border.all(color: SleeplyColors.ink, width: 1.5),
              ),
              child: Icon(icon, size: 17, color: iconFg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontSize: 13.5),
                  ),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontSize: 11),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            trailing,
          ],
        ),
      ),
    );
  }
}

class _SettingsSwitchTile extends StatelessWidget {
  const _SettingsSwitchTile({
    required this.icon,
    required this.iconBg,
    required this.iconFg,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.onTapBody,
    this.activeTrackColor = SleeplyColors.catGreen,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconFg;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  final VoidCallback? onTapBody;
  final Color activeTrackColor;

  @override
  Widget build(BuildContext context) {
    return SleeplyInnerCard(
      borderRadius: 18,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: onTapBody,
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: iconBg,
                      shape: BoxShape.circle,
                      border: Border.all(color: SleeplyColors.ink, width: 1.5),
                    ),
                    child: Icon(icon, size: 17, color: iconFg),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium
                                    ?.copyWith(fontSize: 13.5),
                              ),
                            ),
                            if (onTapBody != null) ...[
                              const SizedBox(width: 4),
                              const Icon(LucideIcons.chevronRight, size: 14),
                            ],
                          ],
                        ),
                        Text(
                          subtitle,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          SleeplySwitch(
            value: value,
            semanticLabel: title,
            activeTrackColor: activeTrackColor,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
