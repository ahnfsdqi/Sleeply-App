import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../providers/settings_provider.dart';
import '../../services/device_admin_service.dart';
import '../../theme/sleeply_decorations.dart';
import '../../theme/sleeply_theme.dart';
import '../sleeply_button.dart';
import '../sleeply_card.dart';
import 'device_admin_modal.dart';

/// Memeriksa izin Device Admin dan overlay (tampil di atas aplikasi lain).
/// Bila salah satu belum aktif, tampilkan panduan untuk mengaktifkannya.
Future<bool> ensureSleepLockPermissions(BuildContext context) async {
  final settingsProv = context.read<SettingsProvider>();
  final deviceAdmin = context.read<DeviceAdminService>();

  await settingsProv.syncSystemAdminStatus();
  final adminActive = settingsProv.settings.deviceAdmin;
  final overlayGranted = await deviceAdmin.isOverlayPermissionGranted();

  if (adminActive && overlayGranted) return true;
  if (!context.mounted) return false;

  await showDialog<bool>(
    context: context,
    builder: (_) => _SleepLockPermissionDialog(
      initialAdminActive: adminActive,
      initialOverlayGranted: overlayGranted,
    ),
  );

  await settingsProv.syncSystemAdminStatus();
  final finalOverlay = await deviceAdmin.isOverlayPermissionGranted();
  return settingsProv.settings.deviceAdmin && finalOverlay;
}

class _SleepLockPermissionDialog extends StatefulWidget {
  const _SleepLockPermissionDialog({
    required this.initialAdminActive,
    required this.initialOverlayGranted,
  });

  final bool initialAdminActive;
  final bool initialOverlayGranted;

  @override
  State<_SleepLockPermissionDialog> createState() =>
      _SleepLockPermissionDialogState();
}

class _SleepLockPermissionDialogState
    extends State<_SleepLockPermissionDialog> {
  late bool _adminActive = widget.initialAdminActive;
  late bool _overlayGranted = widget.initialOverlayGranted;
  bool _busyAdmin = false;
  bool _busyOverlay = false;

  bool get _allGranted => _adminActive && _overlayGranted;

  Future<void> _activateAdmin() async {
    if (_busyAdmin || _busyOverlay) return;
    final settingsProv = context.read<SettingsProvider>();
    setState(() => _busyAdmin = true);

    final approved = await showDeviceAdminPermissionDialog(context);
    if (!mounted) return;
    if (approved) {
      await settingsProv.enableDeviceAdmin();
    }
    if (!mounted) return;

    await settingsProv.syncSystemAdminStatus();
    final active = settingsProv.settings.deviceAdmin;
    if (!mounted) return;
    setState(() {
      _adminActive = active;
      _busyAdmin = false;
    });
  }

  Future<void> _activateOverlay() async {
    if (_busyAdmin || _busyOverlay) return;
    setState(() => _busyOverlay = true);

    final granted = await context
        .read<DeviceAdminService>()
        .requestOverlayPermission();
    if (!mounted) return;
    setState(() {
      _overlayGranted = granted;
      _busyOverlay = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SleeplyCard(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: SleeplyColors.accentYellow,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: SleeplyDecorations.borderColor(context),
                          width: 1.5,
                        ),
                      ),
                      child: const Icon(
                        LucideIcons.shieldAlert,
                        size: 20,
                        color: SleeplyColors.ink,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _allGranted
                                ? 'Izin Sleep Lock Lengkap'
                                : 'Izin Sleep Lock Belum Lengkap',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Diperlukan untuk kunci layar otomatis & Sleep Well',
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
                const SizedBox(height: 12),
                Text(
                  'Sleeply membutuhkan dua izin sistem Android berikut agar jadwal tidur aktif dapat mengunci layar dan menampilkan layar Sleep Well secara otomatis dari latar belakang.',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(fontSize: 12.5, height: 1.4),
                ),
                const SizedBox(height: 14),
                _PermissionCheckItem(
                  icon: LucideIcons.shieldCheck,
                  title: 'Device Administrator',
                  description: _adminActive
                      ? 'Aktif — Sleeply dapat menampilkan Sleep Well saat jadwal tidur tiba.'
                      : 'Belum aktif — wajib agar Sleep Lock dapat aktif otomatis.',
                  active: _adminActive,
                  busy: _busyAdmin,
                  onActivate: _activateAdmin,
                ),
                const SizedBox(height: 10),
                _PermissionCheckItem(
                  icon: LucideIcons.eye,
                  title: 'Tampil di Atas Aplikasi Lain',
                  description: _overlayGranted
                      ? 'Aktif — layar Sleep Well dapat muncul di atas aplikasi lain.'
                      : 'Belum aktif — izin overlay (SYSTEM_ALERT_WINDOW) diperlukan agar Sleep Well muncul otomatis.',
                  active: _overlayGranted,
                  busy: _busyOverlay,
                  onActivate: _activateOverlay,
                ),
                const SizedBox(height: 16),
                SleeplyPillButton(
                  label: _allGranted ? 'Selesai' : 'Tutup',
                  backgroundColor: _allGranted
                      ? SleeplyColors.catGreen
                      : SleeplyDecorations.softCreamSurface(context),
                  foregroundColor: SleeplyColors.ink,
                  onPressed: () => Navigator.of(context).pop(_allGranted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PermissionCheckItem extends StatelessWidget {
  const _PermissionCheckItem({
    required this.icon,
    required this.title,
    required this.description,
    required this.active,
    required this.busy,
    required this.onActivate,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool active;
  final bool busy;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) {
    final border = SleeplyDecorations.borderColor(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: SleeplyDecorations.softCreamSurface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: active ? SleeplyColors.catGreen : SleeplyColors.accentYellow,
              shape: BoxShape.circle,
              border: Border.all(color: SleeplyColors.ink, width: 1.5),
            ),
            child: Icon(icon, size: 17, color: SleeplyColors.ink),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontSize: 13, fontWeight: FontWeight.w800),
                      ),
                    ),
                    Icon(
                      active ? LucideIcons.circleCheck : LucideIcons.circleX,
                      size: 16,
                      color: active
                          ? SleeplyColors.successFg
                          : SleeplyColors.dangerFg,
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  description,
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(fontSize: 11.5, height: 1.35),
                ),
                if (!active) ...[
                  const SizedBox(height: 8),
                  SleeplyPillButton(
                    label: busy ? 'Membuka Pengaturan...' : 'Aktifkan Izin',
                    isLoading: busy,
                    minHeight: 36,
                    backgroundColor: SleeplyColors.accentYellow,
                    foregroundColor: SleeplyColors.ink,
                    onPressed: busy ? null : onActivate,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
