import 'package:flutter/material.dart';
import '../theme/sleeply_decorations.dart';
import '../theme/sleeply_theme.dart';

class SleeplyCard extends StatelessWidget {
  const SleeplyCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color,
    this.shadowColor,
    this.roundedUniform = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? shadowColor;
  final bool roundedUniform;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: SleeplyDecorations.hardShadowCard(
        context,
        color: color,
        shadowOverride: shadowColor,
        borderRadius: roundedUniform
            ? SleeplyDecorations.roundCardRadius
            : SleeplyDecorations.asymmetricCardRadius,
      ),
      child: ClipRRect(
        borderRadius: roundedUniform
            ? SleeplyDecorations.roundCardRadius
            : SleeplyDecorations.asymmetricCardRadius,
        child: Padding(
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

class SleeplyAccentFrame extends StatelessWidget {
  const SleeplyAccentFrame({
    super.key,
    required this.child,
    required this.frameColor,
    this.padding = const EdgeInsets.all(12),
  });

  final Widget child;
  final Color frameColor;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: SleeplyDecorations.hardShadowCard(
        context,
        color: frameColor,
        borderRadius: SleeplyDecorations.asymmetricFrameRadius,
      ),
      child: child,
    );
  }
}

class SleeplyInnerCard extends StatelessWidget {
  const SleeplyInnerCard({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.borderRadius = 20,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: SleeplyDecorations.cardSurface(context),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: SleeplyDecorations.borderColor(context),
          width: 1.5,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Padding(
          padding: padding,
          child: child,
        ),
      ),
    );
  }
}

class SleeplySwitch extends StatelessWidget {
  const SleeplySwitch({
    super.key,
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
    this.activeTrackColor = SleeplyColors.catGreen,
  });

  final bool value;
  final ValueChanged<bool> onChanged;
  final String semanticLabel;
  final Color activeTrackColor;

  @override
  Widget build(BuildContext context) {
    final border = SleeplyDecorations.borderColor(context);
    return Semantics(
      toggled: value,
      label: semanticLabel,
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(999),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 44),
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              width: 48,
              height: 28,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                color: value ? activeTrackColor : SleeplyColors.hairline,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: border, width: 1.5),
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                alignment:
                    value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: SleeplyColors.ink, width: 1.5),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
