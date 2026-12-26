import 'package:flutter/material.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';

class SleeplyPillButton extends StatelessWidget {
  const SleeplyPillButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.backgroundColor = SleeplyColors.accentYellow,
    this.foregroundColor = SleeplyColors.ink,
    this.icon,
    this.trailingIcon,
    this.withHardShadow = false,
    this.minHeight = 46,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool withHardShadow;
  final double minHeight;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !isLoading;
    final border = SleeplyDecorations.borderColor(context);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onPressed : null,
        borderRadius: BorderRadius.circular(999),
        child: Ink(
          decoration: BoxDecoration(
            color: enabled
                ? backgroundColor
                : backgroundColor.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: border, width: 1.5),
            boxShadow: withHardShadow && enabled
                ? [
                    BoxShadow(
                      color: SleeplyDecorations.shadowColor(context),
                      offset: const Offset(2, 2),
                      blurRadius: 0,
                    ),
                  ]
                : null,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isLoading) ...[
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: foregroundColor,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ] else if (icon != null) ...[
                    Icon(icon, size: 17, color: foregroundColor),
                    const SizedBox(width: 7),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: foregroundColor,
                          ),
                    ),
                  ),
                  if (trailingIcon != null) ...[
                    const SizedBox(width: 6),
                    Icon(trailingIcon, size: 16, color: foregroundColor),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class SleeplyIconCircleButton extends StatelessWidget {
  const SleeplyIconCircleButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.backgroundColor,
    this.iconColor,
    this.size = 44,
    this.withHardShadow = false,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final Color? backgroundColor;
  final Color? iconColor;
  final double size;
  final bool withHardShadow;

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? SleeplyDecorations.softCreamSurface(context);
    final fg = iconColor ?? SleeplyDecorations.inkColor(context);
    final border = SleeplyDecorations.borderColor(context);

    return Semantics(
      button: true,
      label: semanticLabel,
      child: Tooltip(
        message: semanticLabel,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onPressed,
            customBorder: const CircleBorder(),
            child: Ink(
              width: size < 44 ? 44 : size,
              height: size < 44 ? 44 : size,
              decoration: BoxDecoration(
                color: bg,
                shape: BoxShape.circle,
                border: Border.all(color: border, width: 1.5),
                boxShadow: withHardShadow
                    ? [
                        BoxShadow(
                          color: SleeplyDecorations.shadowColor(context),
                          offset: const Offset(2, 2),
                          blurRadius: 0,
                        ),
                      ]
                    : null,
              ),
              child: Icon(icon, size: 18, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}
