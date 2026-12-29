import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';

void showSleeplyToast(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        duration: const Duration(milliseconds: 2400),
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        content: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: SleeplyColors.ink,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: SleeplyColors.ink, width: 1.5),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black26,
                  offset: Offset(0, 4),
                  blurRadius: 12,
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  LucideIcons.circleCheck,
                  size: 16,
                  color: SleeplyColors.accentYellow,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
}

void showSleeplyReminderBanner(BuildContext context, int reminderMinutes) {
  showDialog<void>(
    context: context,
    barrierColor: Colors.black38,
    builder: (ctx) => Align(
      alignment: Alignment.topCenter,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Material(
            color: Colors.transparent,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 400),
              padding: const EdgeInsets.all(14),
              decoration: SleeplyDecorations.hardShadowCard(ctx),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: SleeplyColors.accentBlue,
                      shape: BoxShape.circle,
                      border: Border.all(color: SleeplyColors.ink, width: 1.5),
                    ),
                    child: const Icon(
                      LucideIcons.bellRing,
                      size: 18,
                      color: SleeplyColors.ink,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Pengingat Tidur Sleeply',
                                style: Theme.of(ctx)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontSize: 13.5),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: SleeplyColors.accentYellow,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: SleeplyColors.ink,
                                  width: 1.2,
                                ),
                              ),
                              child: Text(
                                '$reminderMinutes mnt lagi',
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: SleeplyColors.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Waktu tidur segera dimulai! Jamendo Music pilihanmu siap menemani dan layar akan terkunci otomatis.',
                          style: Theme.of(ctx)
                              .textTheme
                              .bodySmall
                              ?.copyWith(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    tooltip: 'Tutup notifikasi',
                    icon: const Icon(LucideIcons.x, size: 16),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
