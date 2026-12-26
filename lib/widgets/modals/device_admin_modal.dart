import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../theme/sleeply_decorations.dart';
import '../../theme/sleeply_theme.dart';
import '../sleeply_button.dart';
import '../sleeply_card.dart';

Future<bool> showDeviceAdminPermissionDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: SleeplyCard(
          padding: const EdgeInsets.all(22),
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
                      color: SleeplyColors.catGreen,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: SleeplyDecorations.borderColor(ctx),
                        width: 1.5,
                      ),
                    ),
                    child: const Icon(
                      LucideIcons.shieldAlert,
                      color: SleeplyColors.ink,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Aktifkan Device Admin?',
                          style: Theme.of(ctx)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Izin Sistem Android (DevicePolicyManager)',
                          style: Theme.of(ctx)
                              .textTheme
                              .bodySmall
                              ?.copyWith(fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Dengan mengaktifkan izin ini, Sleeply diizinkan mengunci layar otomatis (lockNow()) tepat saat jadwal tidur dimulai.',
                style: Theme.of(ctx)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontSize: 12.5, height: 1.45),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: SleeplyPillButton(
                      label: 'Tolak',
                      backgroundColor: Theme.of(ctx).colorScheme.surface,
                      foregroundColor: Theme.of(ctx).colorScheme.onSurface,
                      onPressed: () => Navigator.of(ctx).pop(false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SleeplyPillButton(
                      label: 'Aktifkan Izin',
                      backgroundColor: SleeplyColors.accentYellow,
                      foregroundColor: SleeplyColors.ink,
                      onPressed: () => Navigator.of(ctx).pop(true),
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
  return result ?? false;
}
