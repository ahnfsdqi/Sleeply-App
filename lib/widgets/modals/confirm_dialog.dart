import 'package:flutter/material.dart';
import '../../theme/sleeply_theme.dart';
import '../sleeply_button.dart';
import '../sleeply_card.dart';

Future<bool> showSleeplyConfirmDialog(
  BuildContext context, {
  required String title,
  required String description,
  String confirmLabel = 'Ya, Lanjutkan',
  Color confirmColor = SleeplyColors.primary,
  Color confirmForeground = SleeplyColors.ink,
}) async {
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
              Text(
                title,
                style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontSize: 19),
              ),
              const SizedBox(height: 8),
              Text(
                description,
                style: Theme.of(ctx)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontSize: 13, height: 1.45),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: SleeplyPillButton(
                      label: 'Batal',
                      backgroundColor: Theme.of(ctx).colorScheme.surface,
                      foregroundColor: Theme.of(ctx).colorScheme.onSurface,
                      onPressed: () => Navigator.of(ctx).pop(false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SleeplyPillButton(
                      label: confirmLabel,
                      backgroundColor: confirmColor,
                      foregroundColor: confirmForeground,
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
