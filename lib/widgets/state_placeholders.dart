import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';
import 'sleeply_button.dart';
import 'sleeply_card.dart';

class SleeplyLoadingState extends StatelessWidget {
  const SleeplyLoadingState({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return SleeplyCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: SleeplyColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class SleeplyEmptyState extends StatelessWidget {
  const SleeplyEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return SleeplyCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 32, color: SleeplyDecorations.mutedColor(context)),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(fontSize: 12.5),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 16),
              SleeplyPillButton(
                label: actionLabel!,
                onPressed: onAction,
                withHardShadow: true,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class SleeplyErrorState extends StatelessWidget {
  const SleeplyErrorState({
    super.key,
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return SleeplyCard(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: SleeplyColors.dangerBg,
              shape: BoxShape.circle,
              border: Border.all(color: SleeplyColors.ink, width: 1.5),
            ),
            child: const Icon(
              LucideIcons.circleX,
              color: SleeplyColors.dangerFg,
              size: 20,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          SleeplyPillButton(
            label: 'Coba Lagi',
            icon: LucideIcons.rotateCcw,
            onPressed: onRetry,
            withHardShadow: true,
          ),
        ],
      ),
    );
  }
}
